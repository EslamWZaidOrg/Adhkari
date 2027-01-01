package app.adhkari.android

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Runs a function of lib/main.dart without a window, until it says that it is done or the time is
 * up. Used on the main thread only.
 */
class BackgroundDart(
    context: Context,
    entrypoint: String,
    timeoutMs: Long,
    private val onDone: () -> Unit,
) {
    private val handler = Handler(Looper.getMainLooper())
    private val engine: FlutterEngine
    private var finished = false

    init {
        val app = context.applicationContext
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(app)
        loader.ensureInitializationComplete(app, null)
        engine = FlutterEngine(app)
        MethodChannel(engine.dartExecutor.binaryMessenger, "adhkari/background").setMethodCallHandler { _, result ->
            result.success(null)
            // Posted, because the engine must not be destroyed inside its own callback.
            handler.post(::finish)
        }
        PlannedAlarms(app).attach(engine.dartExecutor.binaryMessenger)
        Popups.attach(app, engine.dartExecutor.binaryMessenger)
        Adhan.attach(app, engine.dartExecutor.binaryMessenger)
        Voice.attach(app, engine.dartExecutor.binaryMessenger)
        LockCard.attach(app, engine.dartExecutor.binaryMessenger)
        handler.postDelayed(::finish, timeoutMs)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), entrypoint),
        )
    }

    /** Stops without a word to [onDone]. */
    fun cancel() = close()

    private fun finish() {
        if (close()) onDone()
    }

    private fun close(): Boolean {
        if (finished) return false
        finished = true
        handler.removeCallbacksAndMessages(null)
        engine.destroy()
        return true
    }
}
