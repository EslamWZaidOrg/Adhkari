package app.adhkari.android

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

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
        val pending = goAsync()
        val handler = Handler(Looper.getMainLooper())
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context.applicationContext)
        loader.ensureInitializationComplete(context.applicationContext, null)
        val engine = FlutterEngine(context.applicationContext)

        var finished = false
        fun finish() {
            if (finished) return
            finished = true
            handler.removeCallbacksAndMessages(null)
            engine.destroy()
            pending.finish()
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "adhkari/background").setMethodCallHandler { _, result ->
            result.success(null)
            // Posted, because the engine must not be destroyed inside its own callback.
            handler.post(::finish)
        }
        PlannedAlarms(context.applicationContext).attach(engine.dartExecutor.binaryMessenger)
        handler.postDelayed(::finish, TIMEOUT_MS)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "syncInBackground"),
        )
    }
}
