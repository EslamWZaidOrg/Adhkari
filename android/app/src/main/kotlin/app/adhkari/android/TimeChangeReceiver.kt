package app.adhkari.android

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Reminders are stored as absolute moments, so they are planned again when the clock or the time
 * zone changes, and after an update of the app. The planning itself is in Dart: syncInBackground in lib/main.dart.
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
        )
        if (intent.action !in wanted) return
        LibraryNewsJob.schedule(context)
        val pending = goAsync()
        BackgroundDart(context, "syncInBackground", TIMEOUT_MS) { pending.finish() }
    }
}
