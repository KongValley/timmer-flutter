package com.kongvalley.sportcheckin

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.view.Display
import android.view.Surface
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import java.util.WeakHashMap

/**
 * Unlocks 120Hz+ / max native refresh rates on Android panels by configuring
 * WindowManager preferredDisplayModeId/preferredRefreshRate, Android 15+
 * frame-rate power-saving & touch-boost hints, and Android 12-16 Surface.setFrameRate.
 */
class DisplayRefreshRateHelper(private val context: Context) {

    enum class RefreshMode(val wireName: String) {
        HIGHEST("highest"),
        ADAPTIVE("adaptive"),
        STANDARD("standard");

        companion object {
            fun fromWire(value: String?): RefreshMode {
                return entries.firstOrNull { it.wireName == value } ?: HIGHEST
            }
        }
    }

    private val displayManager: DisplayManager? =
        context.getSystemService(DisplayManager::class.java)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val surfaceCallbacks = WeakHashMap<SurfaceView, SurfaceFrameRateCallback>()
    private var displayListener: DisplayManager.DisplayListener? = null
    private var attachedActivity: Activity? = null
    private var refreshMode: RefreshMode = RefreshMode.HIGHEST
    private var lastAppliedTargetRate: Float = 0f

    fun attach(activity: Activity) {
        attachedActivity = activity
        if (displayListener == null) {
            val listener = object : DisplayManager.DisplayListener {
                override fun onDisplayAdded(displayId: Int) = apply(activity)
                override fun onDisplayRemoved(displayId: Int) = Unit
                override fun onDisplayChanged(displayId: Int) = apply(activity)
            }
            displayListener = listener
            displayManager?.registerDisplayListener(listener, mainHandler)
        }
        apply(activity)
        activity.window?.decorView?.post { apply(activity) }
    }

    fun detach() {
        displayListener?.let { displayManager?.unregisterDisplayListener(it) }
        displayListener = null
        surfaceCallbacks.forEach { (surfaceView, callback) ->
            surfaceView.holder.removeCallback(callback)
        }
        surfaceCallbacks.clear()
        attachedActivity = null
    }

    fun setRefreshMode(activity: Activity, modeWire: String?) {
        refreshMode = RefreshMode.fromWire(modeWire)
        apply(activity)
    }

    fun apply(activity: Activity) {
        val window = activity.window ?: return
        val display = getActiveDisplay(activity) ?: return
        val selectedMode = pickModeForSetting(display, refreshMode) ?: return
        val targetRate = selectedMode.refreshRate
        lastAppliedTargetRate = targetRate

        val attrs = window.attributes
        var changed = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            attrs.preferredDisplayModeId != selectedMode.modeId
        ) {
            attrs.preferredDisplayModeId = selectedMode.modeId
            changed = true
        }
        if (attrs.preferredRefreshRate != targetRate) {
            attrs.preferredRefreshRate = targetRate
            changed = true
        }
        if (changed) {
            window.attributes = attrs
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            when (refreshMode) {
                RefreshMode.HIGHEST -> {
                    window.setFrameRatePowerSavingsBalanced(false)
                    window.setFrameRateBoostOnTouchEnabled(true)
                    window.decorView.requestedFrameRate = targetRate
                }
                RefreshMode.ADAPTIVE -> {
                    window.setFrameRatePowerSavingsBalanced(true)
                    window.setFrameRateBoostOnTouchEnabled(true)
                    window.decorView.requestedFrameRate =
                        View.REQUESTED_FRAME_RATE_CATEGORY_HIGH
                }
                RefreshMode.STANDARD -> {
                    window.setFrameRatePowerSavingsBalanced(true)
                    window.setFrameRateBoostOnTouchEnabled(false)
                    window.decorView.requestedFrameRate = targetRate
                }
            }
        }

        applySurfaceHints(window.decorView, targetRate, refreshMode)

        Log.d(
            TAG,
            "apply: mode=${refreshMode.wireName} modeId=${selectedMode.modeId} " +
                "targetRate=${targetRate}Hz supported=${display.supportedModes.joinToString { "${it.refreshRate.toInt()}Hz" }}",
        )
    }

    fun getDisplayInfo(activity: Activity? = attachedActivity): Map<String, Any?> {
        val display = activity?.let { getActiveDisplay(it) }
            ?: displayManager?.getDisplay(Display.DEFAULT_DISPLAY)
            ?: return emptyMap()
        val currentMode = display.mode
        val highestMode = pickHighestRefreshMode(display) ?: currentMode
        val selectedMode = pickModeForSetting(display, refreshMode) ?: highestMode
        val rates = display.supportedModes
            .map { it.refreshRate.toDouble() }
            .distinct()
            .sorted()
        return mapOf(
            "mode" to refreshMode.wireName,
            "currentRefreshRate" to currentMode.refreshRate.toDouble(),
            "targetRefreshRate" to (
                if (lastAppliedTargetRate > 0f) lastAppliedTargetRate.toDouble()
                else selectedMode.refreshRate.toDouble()
                ),
            "maxSupportedRefreshRate" to highestMode.refreshRate.toDouble(),
            "activeModeId" to currentMode.modeId,
            "preferredModeId" to selectedMode.modeId,
            "supportedRefreshRates" to rates,
        )
    }

    fun openDisplaySettings() {
        val displayIntent = Intent(Settings.ACTION_DISPLAY_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (displayIntent.resolveActivity(context.packageManager) != null) {
            context.startActivity(displayIntent)
            return
        }
        val appIntent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.fromParts("package", context.packageName, null)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (appIntent.resolveActivity(context.packageManager) != null) {
            context.startActivity(appIntent)
        }
    }

    private fun getActiveDisplay(activity: Activity): Display? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            activity.display ?: displayManager?.getDisplay(Display.DEFAULT_DISPLAY)
        } else {
            @Suppress("DEPRECATION")
            activity.windowManager?.defaultDisplay
        }
    }

    private fun sameResolutionCandidates(display: Display): List<Display.Mode> {
        val currentMode = display.mode
        val allModes = display.supportedModes.toList()
        if (allModes.isEmpty()) return listOf(currentMode)
        val sameRes = allModes.filter {
            it.physicalWidth == currentMode.physicalWidth &&
                it.physicalHeight == currentMode.physicalHeight
        }
        return if (sameRes.isNotEmpty()) sameRes else allModes
    }

    private fun pickHighestRefreshMode(display: Display): Display.Mode? {
        val currentMode = display.mode
        return sameResolutionCandidates(display).maxWithOrNull(
            compareBy<Display.Mode> { it.refreshRate }
                .thenBy { it.modeId == currentMode.modeId },
        ) ?: currentMode
    }

    private fun pickStandard60Mode(display: Display): Display.Mode? {
        val currentMode = display.mode
        val candidates = sameResolutionCandidates(display)
        return candidates
            .filter { it.refreshRate <= 60.5f }
            .maxByOrNull { it.refreshRate }
            ?: candidates.minByOrNull { it.refreshRate }
            ?: currentMode
    }

    private fun pickModeForSetting(display: Display, mode: RefreshMode): Display.Mode? {
        return when (mode) {
            RefreshMode.HIGHEST, RefreshMode.ADAPTIVE -> pickHighestRefreshMode(display)
            RefreshMode.STANDARD -> pickStandard60Mode(display)
        }
    }

    private fun applySurfaceHints(root: View?, targetRate: Float, mode: RefreshMode) {
        if (root == null) return
        if (root is SurfaceView) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
                root.requestedFrameRate = when (mode) {
                    RefreshMode.ADAPTIVE -> View.REQUESTED_FRAME_RATE_CATEGORY_HIGH
                    RefreshMode.HIGHEST, RefreshMode.STANDARD -> targetRate
                }
            }
            val callback = surfaceCallbacks.getOrPut(root) {
                SurfaceFrameRateCallback(targetRate, mode).also { root.holder.addCallback(it) }
            }
            callback.updateTarget(targetRate, mode)
            applyToValidSurface(root.holder, targetRate, mode)
        }
        if (root is ViewGroup) {
            for (i in 0 until root.childCount) {
                applySurfaceHints(root.getChildAt(i), targetRate, mode)
            }
        }
    }

    private class SurfaceFrameRateCallback(
        @Volatile private var targetRate: Float,
        @Volatile private var refreshMode: RefreshMode,
    ) : SurfaceHolder.Callback {

        fun updateTarget(rate: Float, mode: RefreshMode) {
            targetRate = rate
            refreshMode = mode
        }

        override fun surfaceCreated(holder: SurfaceHolder) {
            applyToValidSurface(holder, targetRate, refreshMode)
        }

        override fun surfaceChanged(
            holder: SurfaceHolder,
            format: Int,
            width: Int,
            height: Int,
        ) {
            applyToValidSurface(holder, targetRate, refreshMode)
        }

        override fun surfaceDestroyed(holder: SurfaceHolder) = Unit
    }

    companion object {
        private const val TAG = "DisplayRefreshHelper"

        private fun applyToValidSurface(
            holder: SurfaceHolder,
            targetRate: Float,
            mode: RefreshMode,
        ) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
            val surface = holder.surface
            if (!surface.isValid) return
            val compatibility = when (mode) {
                RefreshMode.HIGHEST -> {
                    if (Build.VERSION.SDK_INT >= 36) {
                        Surface.FRAME_RATE_COMPATIBILITY_AT_LEAST
                    } else {
                        Surface.FRAME_RATE_COMPATIBILITY_FIXED_SOURCE
                    }
                }
                RefreshMode.ADAPTIVE, RefreshMode.STANDARD ->
                    Surface.FRAME_RATE_COMPATIBILITY_DEFAULT
            }
            val strategy = when (mode) {
                RefreshMode.HIGHEST -> Surface.CHANGE_FRAME_RATE_ALWAYS
                RefreshMode.ADAPTIVE, RefreshMode.STANDARD ->
                    Surface.CHANGE_FRAME_RATE_ONLY_IF_SEAMLESS
            }
            try {
                surface.setFrameRate(targetRate, compatibility, strategy)
            } catch (e: Exception) {
                Log.w(TAG, "surface.setFrameRate failed: ${e.message}")
            }
        }
    }
}
