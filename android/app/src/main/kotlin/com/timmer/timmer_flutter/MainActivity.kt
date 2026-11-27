package com.timmer.timmer_flutter

import android.media.Ringtone
import android.media.RingtoneManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var activeRingtone: Ringtone? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.timmer.timmer_flutter/alert"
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
        stopAlertSound()
        super.onDestroy()
    }
}
