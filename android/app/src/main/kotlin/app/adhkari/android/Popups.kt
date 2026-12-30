package app.adhkari.android

import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * A short dhikr that slides in over the screen and goes away by itself, only for who switched it on
 * and allowed "display over other apps". The times and words are planned in Dart
 * (lib/features/reminders/popup_plan.dart); here they are kept and shown.
 */
object Popups {
    private const val STORE = "popups"
    private const val KEY = "planned"
    private const val SHOWN = "shownUpTo"

    /** Later than this the moment has passed. Also in popup_plan.dart. */
    private const val LATE_MS = 20 * 60_000L

    /** How much later than planned Android may deliver it. */
    private const val WINDOW_MS = 10 * 60_000L

    fun attach(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "adhkari/popup").setMethodCallHandler { call, result ->
            when (call.method) {
                "allowed" -> result.success(Settings.canDrawOverlays(context))
                "openSettings" -> {
                    val intent = Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:${context.packageName}"),
                    ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    result.success(runCatching { context.startActivity(intent) }.isSuccess)
                }
                "plan" -> {
                    val items = JSONArray()
                    call.arguments<List<Map<String, Any>>>()?.forEach {
                        items.put(JSONObject().put("at", it["at"]).put("text", it["text"]))
                    }
                    store(context).edit().putString(KEY, items.toString()).apply()
                    scheduleNext(context)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun store(context: Context) = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)

    private fun planned(context: Context): List<Pair<Long, String>> = runCatching {
        val items = JSONArray(store(context).getString(KEY, "[]"))
        (0 until items.length()).map { items.getJSONObject(it).run { getLong("at") to getString("text") } }
    }.getOrDefault(emptyList())

    /** One alarm, for the soonest one still to come. */
    fun scheduleNext(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        // One whose alarm is still on its way stays: planning again must not lose it.
        val next = waiting(context).minByOrNull { it.first }
        val intent = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, PopupReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        // Not exact, and it does not wake the phone: a popup nobody sees is no use.
        if (next == null) alarms.cancel(intent) else alarms.setWindow(AlarmManager.RTC, next.first, WINDOW_MS, intent)
    }

    /** Those not handled yet and not too old. */
    private fun waiting(context: Context): List<Pair<Long, String>> {
        val now = System.currentTimeMillis()
        // A clock that was turned back must not hold everything up.
        val shown = store(context).getLong(SHOWN, 0).let { if (it > now) 0 else it }
        return planned(context).filter { it.first > shown && now - it.first < LATE_MS }
    }

    /** The one that is due now, taken off the list. */
    fun take(context: Context): String? {
        val now = System.currentTimeMillis()
        val due = waiting(context).filter { it.first <= now }.maxByOrNull { it.first } ?: return null
        store(context).edit().putLong(SHOWN, due.first).apply()
        return due.second
    }
}

class PopupReceiver : BroadcastReceiver() {
    private companion object {
        // Under the time a receiver is given.
        const val SHOWN_MS = 8_000L
    }

    override fun onReceive(context: Context, intent: Intent) {
        // After a restart or an update the alarm has to be set again.
        if (intent.action != null) {
            Popups.scheduleNext(context)
            return
        }
        val text = Popups.take(context)
        Popups.scheduleNext(context)
        val awake = context.getSystemService(PowerManager::class.java)?.isInteractive == true
        val locked = context.getSystemService(KeyguardManager::class.java)?.isKeyguardLocked == true
        if (text == null || !awake || locked || MainActivity.isVisible || !Settings.canDrawOverlays(context)) return
        show(context.applicationContext, text, goAsync())
    }

    private fun show(context: Context, text: String, pending: PendingResult) {
        val windows = context.getSystemService(WindowManager::class.java)
        val density = context.resources.displayMetrics.density
        fun dp(value: Int) = (value * density).toInt()
        val view = TextView(context).apply {
            this.text = text
            textSize = 18f
            setTextColor(context.getColor(R.color.widget_text))
            textDirection = View.TEXT_DIRECTION_RTL
            setLineSpacing(0f, 1.3f)
            setPadding(dp(18), dp(14), dp(18), dp(14))
            background = GradientDrawable().apply {
                setColor(context.getColor(R.color.widget_surface))
                cornerRadius = dp(18).toFloat()
                setStroke(dp(1), context.getColor(R.color.widget_accent))
            }
        }
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
        val params = WindowManager.LayoutParams(
            minOf(dp(300), context.resources.displayMetrics.widthPixels - dp(32)),
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.RIGHT
            x = dp(12)
            y = dp(96)
            // The system slides it in from the side. Moving the view ourselves can leave the
            // words outside the window when frames are slow to come.
            windowAnimations = android.R.style.Animation_Translucent
        }
        val handler = Handler(Looper.getMainLooper())
        var done = false
        fun close() {
            if (done) return
            done = true
            handler.removeCallbacksAndMessages(null)
            runCatching { windows.removeView(view) }
            pending.finish()
        }
        view.setOnClickListener { close() }
        try {
            windows.addView(view, params)
        } catch (e: Exception) {
            pending.finish()
            return
        }
        handler.postDelayed({ close() }, SHOWN_MS)
    }
}
