package com.kongvalley.sportcheckin

import android.Manifest
import android.content.pm.PackageManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var activeRingtone: Ringtone? = null
    private var liveIslandController: HyperIslandController? = null
    private var liveIslandChannel: MethodChannel? = null
    private var displayChannel: MethodChannel? = null
    private var displayRefreshHelper: DisplayRefreshRateHelper? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val helper = DisplayRefreshRateHelper(applicationContext)
        displayRefreshHelper = helper
        helper.attach(this)
    }

    override fun onResume() {
        super.onResume()
        displayRefreshHelper?.apply(this)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            displayRefreshHelper?.apply(this)
        }
    }

    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        displayRefreshHelper?.apply(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.kongvalley.sportcheckin/alert",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "playAlert" -> {
                    playAlertSound()
                    result.success(null)
                }
                "stopAlert" -> {
                    stopAlertSound()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        val controller = HyperIslandController(applicationContext)
        liveIslandController = controller

        val islandChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.kongvalley.sportcheckin/live_island",
        )
        liveIslandChannel = islandChannel

        TimerNotificationReceiver.actionListener = { actionName ->
            runOnUiThread {
                liveIslandChannel?.invokeMethod("onIslandAction", actionName)
            }
        }

        islandChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getCapabilities" -> {
                    result.success(controller.getCapabilities())
                }
                "requestNotificationPermission" -> {
                    requestNotificationPermission(controller, result)
                }
                "openNotificationSettings" -> {
                    controller.openNotificationSettings()
                    result.success(null)
                }
                "syncTimer" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = (call.arguments as? Map<String, Any?>) ?: emptyMap()
                    result.success(controller.syncState(args))
                }
                "cancel" -> {
                    controller.cancelLiveNotification()
                    result.success(null)
                }
                "getDisplayRefreshInfo" -> {
                    result.success(displayRefreshHelper?.getDisplayInfo(this) ?: emptyMap<String, Any?>())
                }
                "consumePendingAction" -> {
                    result.success(TimerNotificationReceiver.consumePendingAction())
                }
                else -> result.notImplemented()
            }
        }

        val refreshChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.kongvalley.sportcheckin/display",
        )
        displayChannel = refreshChannel
        refreshChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setRefreshMode" -> {
                    val mode = call.argument<String>("mode")
                    displayRefreshHelper?.setRefreshMode(this, mode)
                    result.success(displayRefreshHelper?.getDisplayInfo(this) ?: emptyMap<String, Any?>())
                }
                "getDisplayRefreshInfo" -> {
                    result.success(displayRefreshHelper?.getDisplayInfo(this) ?: emptyMap<String, Any?>())
                }
                "openDisplaySettings" -> {
                    displayRefreshHelper?.openDisplaySettings()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        window?.decorView?.post { displayRefreshHelper?.apply(this) }
    }

    private fun requestNotificationPermission(
        controller: HyperIslandController,
        result: MethodChannel.Result,
    ) {
        if (controller.hasPostNotificationsPermission() ||
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU
        ) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE_POST_NOTIFICATIONS,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == REQUEST_CODE_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun playAlertSound() {
        try {
            stopAlertSound()
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            if (uri != null) {
                val ringtone = RingtoneManager.getRingtone(applicationContext, uri)
                activeRingtone = ringtone
                ringtone?.play()
            }
        } catch (_: Exception) {
            // Ignore audio playback issues on devices without a default notification tone.
        }
    }

    private fun stopAlertSound() {
        try {
            activeRingtone?.stop()
        } catch (_: Exception) {
        } finally {
            activeRingtone = null
        }
    }

    override fun onDestroy() {
        TimerNotificationReceiver.actionListener = null
        liveIslandChannel?.setMethodCallHandler(null)
        liveIslandChannel = null
        displayChannel?.setMethodCallHandler(null)
        displayChannel = null
        pendingPermissionResult = null
        displayRefreshHelper?.detach()
        displayRefreshHelper = null
        stopAlertSound()
        super.onDestroy()
    }

    companion object {
        private const val REQUEST_CODE_POST_NOTIFICATIONS = 4101
    }
}
