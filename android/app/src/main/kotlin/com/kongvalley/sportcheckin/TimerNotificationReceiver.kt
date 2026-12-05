package com.kongvalley.sportcheckin

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Receives interactive button taps from Xiaomi Super Island / Android Live Update notifications
 * and forwards them to the active Flutter engine callback.
 */
class TimerNotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val mappedAction = when (intent?.action) {
            ACTION_PAUSE -> "pause"
            ACTION_RESUME -> "resume"
            ACTION_NEXT_STEP -> "nextStep"
            ACTION_FINISH -> "finishEarly"
            else -> null
        } ?: return

        val listener = actionListener
        if (listener != null) {
            listener.invoke(mappedAction)
            return
        }

        synchronized(pendingLock) {
            pendingAction = mappedAction
        }
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        runCatching { context.startActivity(launchIntent) }
    }

    companion object {
        const val ACTION_PAUSE = "com.kongvalley.sportcheckin.ACTION_TIMER_PAUSE"
        const val ACTION_RESUME = "com.kongvalley.sportcheckin.ACTION_TIMER_RESUME"
        const val ACTION_NEXT_STEP = "com.kongvalley.sportcheckin.ACTION_TIMER_NEXT_STEP"
        const val ACTION_FINISH = "com.kongvalley.sportcheckin.ACTION_TIMER_FINISH"

        private val pendingLock = Any()

        @Volatile
        private var pendingAction: String? = null

        @Volatile
        var actionListener: ((String) -> Unit)? = null

        fun consumePendingAction(): String? = synchronized(pendingLock) {
            val next = pendingAction
            pendingAction = null
            next
        }
    }
}
