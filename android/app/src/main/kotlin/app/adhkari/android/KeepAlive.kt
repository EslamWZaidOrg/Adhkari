package app.adhkari.android

import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Keeps the adhan and the spoken dhikr alive without a service that stands: their alarms are set
 * again from what is kept whenever the app gets a moment (boot, update, clock, permission, a push, the
 * widget, the job every few hours). Also what the app asks about this (lib/features/always).
 */
object KeepAlive {
    fun rearm(context: Context) {
        val app = context.applicationContext
        LibraryNewsJob.schedule(app)
        Adhan.noteMissed(app)
        Adhan.scheduleNext(app)
        Voice.scheduleNext(app)
    }

    fun attach(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "adhkari/alive").setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> result.success(state(context))
                "openAutostart" -> result.success(openAutostart(context))
                "dismiss" -> {
                    Adhan.store(context).edit().remove(Adhan.LAST_RESULT).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun state(context: Context): Map<String, Any?> {
        Adhan.noteMissed(context)
        val adhan = Adhan.store(context)
        val voice = Voice.store(context)
        return mapOf(
            "manufacturer" to Build.MANUFACTURER,
            "adhanAt" to adhan.getLong(Adhan.LAST_AT, 0).takeIf { it > 0 },
            "adhanResult" to adhan.getString(Adhan.LAST_RESULT, null),
            "voiceAt" to voice.getLong(Voice.LAST_AT, 0).takeIf { it > 0 },
            "voiceResult" to voice.getString(Voice.LAST_RESULT, null),
        )
    }

    /**
     * The pages by which some makers let an app start by itself. They are not part of Android and
     * change from version to version, so each is only tried; the page of the app is the way out.
     */
    private fun autostartPages(): List<ComponentName> = when (Build.MANUFACTURER.lowercase()) {
        "xiaomi", "redmi", "poco" -> listOf(
            ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
        )
        "oppo", "realme", "oneplus" -> listOf(
            ComponentName("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
            ComponentName("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
            ComponentName("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
        )
        "vivo", "iqoo" -> listOf(
            ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
        )
        "huawei" -> listOf(
            ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
        )
        "honor" -> listOf(
            ComponentName("com.hihonor.systemmanager", "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
        )
        else -> emptyList()
    }

    private fun openAutostart(context: Context): Boolean {
        val intents = autostartPages().map { Intent().setComponent(it) } + Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", context.packageName, null),
        )
        for (intent in intents) {
            try {
                context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return true
            } catch (_: ActivityNotFoundException) {
                // The next one.
            } catch (_: SecurityException) {
                // Closed to other apps on this version.
            }
        }
        return false
    }
}

/**
 * A push woke the app: a good moment to look at the alarms. Firebase's own receivers get the same
 * message and do what it says.
 */
class PushRearmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = KeepAlive.rearm(context)
}
