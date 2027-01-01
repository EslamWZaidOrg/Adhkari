package app.adhkari.android

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Reminders are stored as absolute moments, so they are planned again when the clock or the time
 * zone changes, after an update of the app, and when exact alarms are allowed. The planning itself is in Dart: syncInBackground in lib/main.dart.
 */
class TimeChangeReceiver : BroadcastReceiver() {
    private companion object {
        const val TIMEOUT_MS = 9_000L
    }

    override fun onReceive(context: Context, intent: Intent) {
        val wanted = listOf(
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
            // An update can bring new kinds of reminders: planned without waiting to be opened.
            Intent.ACTION_MY_PACKAGE_REPLACED,
            // Android 12 and later: the alarms planned until now become exact.
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
        )
        if (intent.action !in wanted) return
        if (intent.action == Intent.ACTION_TIME_CHANGED) Adhan.forgetPast(context)
        // The alarms first, from what is kept: Dart may not finish in time.
        KeepAlive.rearm(context)
        val pending = goAsync()
        BackgroundDart(context, "syncInBackground", TIMEOUT_MS) { pending.finish() }
    }
}
