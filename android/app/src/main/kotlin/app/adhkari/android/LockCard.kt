package app.adhkari.android

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * The quiet notification for the lock screen: the next prayer and the progress of the wird. Dart
 * (lib/features/lock_card/lock_card.dart) says what it shows from which moment on; here it is drawn
 * again at each of those moments, by an alarm that does not wake the phone.
 */
object LockCard {
    private const val STORE = "lock_card"
    private const val KEY = "planned"
    private const val NOTIFICATION = 971
    private const val CHANNEL = "lock_card_v2"

    fun attach(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "adhkari/lockcard").setMethodCallHandler { call, result ->
            when (call.method) {
                "plan" -> {
                    val items = JSONArray()
                    call.argument<List<Map<String, Any>>>("items")?.forEach { items.put(JSONObject(it)) }
                    store(context).edit()
                        .putString(KEY, items.toString())
                        .putString("channel", call.argument<String>("channel"))
                        .apply()
                    show(context)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun store(context: Context) = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)

    private fun planned(context: Context): List<JSONObject> = runCatching {
        val items = JSONArray(store(context).getString(KEY, "[]"))
        (0 until items.length()).map(items::getJSONObject)
    }.getOrDefault(emptyList())

    @Suppress("MissingPermission")
    fun show(context: Context) {
        val items = planned(context)
        val now = System.currentTimeMillis()
        val current = items.lastOrNull { it.getLong("at") <= now && now < it.getLong("until") }
        val notifications = NotificationManagerCompat.from(context)
        wake(context, items.map { it.getLong("until") }.filter { it > now }.minOrNull())
        if (current == null || !notifications.areNotificationsEnabled()) {
            notifications.cancel(NOTIFICATION)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Default importance without a sound: since Android 14 the lock screen hides
            // notifications of low importance unless the user asks for them.
            val channel = NotificationChannel(
                CHANNEL,
                store(context).getString("channel", null) ?: context.getString(R.string.receive_wird_label),
                NotificationManager.IMPORTANCE_DEFAULT,
            )
            channel.setSound(null, null)
            channel.enableVibration(false)
            channel.setShowBadge(false)
            channel.lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            context.getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
        val text = current.getString("text")
        notifications.notify(
            NOTIFICATION,
            NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(current.getString("title"))
                .setContentText(text.ifEmpty { null })
                // Its own group: Android then bundles it less readily with other notifications.
                .setGroup(CHANNEL)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setShowWhen(false)
                .setContentIntent(
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse(current.getString("link")),
                    ),
                )
                .build(),
        )
    }

    private fun wake(context: Context, at: Long?) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val intent = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, LockCardReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (at == null) {
            alarms.cancel(intent)
            return
        }
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        try {
            // RTC and not RTC_WAKEUP: it is seen only once the phone is awake anyway.
            if (exact) {
                alarms.setExact(AlarmManager.RTC, at, intent)
                return
            }
        } catch (_: SecurityException) {
            // Taken back just now.
        }
        alarms.setWindow(AlarmManager.RTC, at, 10 * 60_000L, intent)
    }
}

/** The moment the card changes; also puts it back after a restart or an update. */
class LockCardReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = LockCard.show(context)
}
