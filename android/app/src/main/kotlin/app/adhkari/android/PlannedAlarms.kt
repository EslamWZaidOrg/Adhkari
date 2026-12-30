package app.adhkari.android

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Remembers what each planned notification looked like when it was scheduled, so that opening the
 * app does not schedule hundreds of them again. The other side is PlannedAlarms in
 * lib/features/reminders/planned_alarms.dart.
 *
 * A remembered one counts only while Android still has its alarm: a force stop deletes the alarms
 * without telling the app.
 */
class PlannedAlarms(private val context: Context) {
    private val store = context.getSharedPreferences("planned_alarms", Context.MODE_PRIVATE)

    fun attach(messenger: BinaryMessenger): MethodChannel =
        MethodChannel(messenger, "adhkari/alarms").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "load" -> result.success(
                        store.all.filter { (id, value) -> value is String && isSet(id.toIntOrNull()) },
                    )
                    "save" -> {
                        val edit = store.edit().clear()
                        call.arguments<Map<String, String>>()?.forEach { (id, value) -> edit.putString(id, value) }
                        edit.apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

    /** The same intent as the one the plugin schedules with; asking does not create it. */
    private fun isSet(id: Int?): Boolean = id != null && PendingIntent.getBroadcast(
        context,
        id,
        Intent(context, ScheduledNotificationReceiver::class.java),
        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
    ) != null
}
