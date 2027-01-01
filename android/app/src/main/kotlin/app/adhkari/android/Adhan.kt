package app.adhkari.android

import android.app.ActivityManager
import android.app.AlarmManager
import android.app.ApplicationExitInfo
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * The adhan at the time of a prayer. The times and words are planned in Dart
 * (lib/features/reminders/adhan_plan.dart). Here they are kept, one alarm clock is set for the next
 * one, and it starts a short foreground service that plays the whole recording.
 *
 * It sounds as an alarm does, so that a silent or vibrating phone does not hide it. With that
 * switched off in the app it sounds as a notification does.
 *
 * Why a service and not a notification sound: the system cuts a notification sound when another
 * notification arrives or the shade is opened, some phones shorten long ones, and volume keys do not
 * stop it. The notification sound is only the way out when Android refuses to start the service,
 * which happens when exact alarms are not allowed.
 */
object Adhan {
    private const val STORE = "adhan"
    private const val KEY = "planned"
    private const val DONE = "doneUpTo"
    private const val TEST = "test"

    /** The last one that should have sounded, and what became of it. Read by [KeepAlive]. */
    const val LAST_AT = "lastAt"
    const val LAST_RESULT = "lastResult"

    /** How far ahead the button to try the adhan sets its alarm. */
    private const val TEST_MS = 10_000L

    /** Later than this the adhan is not played: the time of the prayer has passed. */
    private const val LATE_MS = 10 * 60_000L

    /** Later than this nothing is shown either, and the notification goes away after it. */
    const val SHOWN_MS = 45 * 60_000L

    /** Also in neither of the id ranges of lib/features/reminders. */
    const val NOTIFICATION = 972

    /** The summary of the group of the adhan, which stands only while it plays. */
    private const val SUMMARY = 974
    private const val PLAYING_CHANNEL = "adhan_playing_v2"
    private const val GROUP = "adhan"
    private val PRAYER_LINK: Uri get() = Uri.parse("adhkari://prayer")

    fun attach(context: Context, messenger: BinaryMessenger) {
        val channel = MethodChannel(messenger, "adhkari/adhan")
        val preview = AdhanPreview(context) { channel.invokeMethod("previewDone", null) }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "plan" -> {
                    plan(context, call.arguments<List<Map<String, Any>>>().orEmpty())
                    result.success(null)
                }
                "test" -> result.success(setTest(context, call.arguments<Map<String, Any>>().orEmpty()))
                "preview" -> result.success(
                    preview.start(
                        call.argument<String>("sound").orEmpty(),
                        call.argument<Double>("volume")?.toFloat() ?: 1f,
                        call.argument<Boolean>("alarm") ?: true,
                    ),
                )
                "stopPreview" -> {
                    preview.stop()
                    result.success(null)
                }
                "state" -> result.success(state(context))
                "raiseVolume" -> {
                    raiseVolume(context)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** What the screen of the adhan says is missing on this phone. */
    private fun state(context: Context): Map<String, Any> {
        val audio = context.getSystemService(AudioManager::class.java)
        return mapOf(
            "alarmVolume" to (audio?.getStreamVolume(AudioManager.STREAM_ALARM) ?: 1),
            "silent" to (audio != null && audio.ringerMode != AudioManager.RINGER_MODE_NORMAL),
            "blocked" to isBlocked(context),
        )
    }

    /** Most of the way up, with the slider of the system on screen. */
    private fun raiseVolume(context: Context) {
        val audio = context.getSystemService(AudioManager::class.java) ?: return
        val wanted = (audio.getStreamMaxVolume(AudioManager.STREAM_ALARM) * 7 + 9) / 10
        try {
            audio.setStreamVolume(AudioManager.STREAM_ALARM, wanted, AudioManager.FLAG_SHOW_UI)
        } catch (_: SecurityException) {
            // Do not disturb guards it on some phones.
        }
    }

    fun attributes(alarm: Boolean): AudioAttributes = AudioAttributes.Builder()
        .setUsage(if (alarm) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    fun store(context: Context) = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)

    /** "played", or why it did not: the names of AdhanTrouble in lib/features/always, and "call", "silentPhone", "dnd". */
    fun record(context: Context, item: JSONObject, result: String) {
        if (item.optBoolean("test")) return
        store(context).edit().putLong(LAST_AT, item.getLong("at")).putString(LAST_RESULT, result).apply()
    }

    /** An alarm that never came: the watchdog. Called before anything drops a past one from the plan. */
    fun noteMissed(context: Context) {
        val now = System.currentTimeMillis()
        val store = store(context)
        val done = store.getLong(DONE, 0)
        val last = store.getLong(LAST_AT, 0)
        val missed = planned(context)
            .filter { val at = it.getLong("at"); at > done && at > last && now - at > LATE_MS }
            .maxByOrNull { it.getLong("at") } ?: return
        record(context, missed, reasonOfMiss(context, missed.getLong("at")))
    }

    /** After the clock was set forward, what seems past was never waited for. */
    fun forgetPast(context: Context) {
        val now = System.currentTimeMillis()
        // One that is due this very moment still comes: the network sets the clock at any time.
        if (store(context).getLong(DONE, 0) !in (now - LATE_MS)..now) {
            store(context).edit().putLong(DONE, now - LATE_MS).apply()
        }
    }

    /** Why an alarm did not come, as far as the phone can tell. */
    private fun reasonOfMiss(context: Context, at: Long): String {
        if (at < System.currentTimeMillis() - SystemClock.elapsedRealtime()) return "off"
        if (wasStopped(context, at)) return "stopped"
        val alarms = context.getSystemService(AlarmManager::class.java)
        if (alarms != null && !canBeExact(alarms)) return "exact"
        val power = context.getSystemService(PowerManager::class.java)
        if (power != null && !power.isIgnoringBatteryOptimizations(context.packageName)) return "battery"
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return "notifications"
        return "unknown"
    }

    /** Whether the app was stopped from outside in the day before [at]. Android 11 and later tell. */
    private fun wasStopped(context: Context, at: Long): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        return runCatching {
            context.getSystemService(ActivityManager::class.java)
                .getHistoricalProcessExitReasons(context.packageName, 0, 8)
                .any {
                    it.reason == ApplicationExitInfo.REASON_USER_REQUESTED &&
                        it.timestamp <= at && at - it.timestamp < 24 * 60 * 60_000L
                }
        }.getOrDefault(false)
    }

    private fun planned(context: Context): List<JSONObject> = runCatching {
        val items = JSONArray(store(context).getString(KEY, "[]"))
        (0 until items.length()).map(items::getJSONObject)
    }.getOrDefault(emptyList())

    private fun plan(context: Context, items: List<Map<String, Any>>) {
        noteMissed(context)
        val now = System.currentTimeMillis()
        val before = planned(context).map { it.getLong("at") }.toSet()
        val kept = JSONArray()
        for (item in items) {
            val at = (item["at"] as Number).toLong()
            // One that is already past counts only if its alarm may still be on its way: switching
            // the adhan on must not sound the prayer of a few minutes ago.
            if (at > now || at in before) kept.put(JSONObject(item))
        }
        store(context).edit().putString(KEY, kept.toString()).apply()
        scheduleNext(context)
    }

    private fun waiting(context: Context): List<JSONObject> {
        val now = System.currentTimeMillis()
        // A clock that was turned back must not hold everything up.
        val done = store(context).getLong(DONE, 0).let { if (it > now) 0 else it }
        return planned(context).filter { it.getLong("at") > done && now - it.getLong("at") < SHOWN_MS }
    }

    private fun intent(context: Context, test: Boolean): PendingIntent = PendingIntent.getBroadcast(
        context,
        if (test) 1 else 0,
        Intent(context, AdhanReceiver::class.java).putExtra(TEST, test),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun canBeExact(alarms: AlarmManager): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()

    /**
     * An alarm clock: Android never delays or limits it, and wakes from doze for it. The phone shows
     * its time as the next alarm. Without the permission it can be late.
     */
    private fun setAlarm(context: Context, at: Long, intent: PendingIntent) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        try {
            if (canBeExact(alarms)) {
                val show = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, PRAYER_LINK)
                alarms.setAlarmClock(AlarmManager.AlarmClockInfo(at, show), intent)
                return
            }
        } catch (_: SecurityException) {
            // Taken back just now.
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
    }

    /** One alarm, for the soonest one still to come. */
    fun scheduleNext(context: Context) {
        val next = waiting(context).minOfOrNull { it.getLong("at") }
        if (next == null) {
            context.getSystemService(AlarmManager::class.java)?.cancel(intent(context, false))
            return
        }
        setAlarm(context, next, intent(context, false))
    }

    /**
     * An adhan a few seconds from now, by the same way as a real one. False when the alarm cannot be
     * exact: it would come at a moment nobody waits for.
     */
    private fun setTest(context: Context, item: Map<String, Any>): Boolean {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return false
        if (!canBeExact(alarms)) return false
        val at = System.currentTimeMillis() + TEST_MS
        store(context).edit().putString(TEST, JSONObject(item).put("at", at).toString()).apply()
        setAlarm(context, at, intent(context, true))
        return true
    }

    /** The one that is due now, marked as handled. */
    private fun take(context: Context): JSONObject? {
        // An alarm may come a moment early.
        val now = System.currentTimeMillis() + 5_000
        val due = waiting(context).filter { it.getLong("at") <= now }.maxByOrNull { it.getLong("at") }
            ?: return null
        store(context).edit().putLong(DONE, due.getLong("at")).apply()
        return due
    }

    fun ring(context: Context) {
        noteMissed(context)
        val item = take(context)
        scheduleNext(context)
        // Nothing due: it was handled already, or it is so late that noteMissed has told of it.
        if (item == null) return
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            record(context, item, "notifications")
            return
        }
        if (System.currentTimeMillis() - item.getLong("at") > LATE_MS) {
            record(context, item, reasonOfMiss(context, item.getLong("at")))
            show(context, quiet(context, item))
            return
        }
        sound(context, item)
    }

    /** The alarm of the button to try it: everything as for a prayer. */
    fun ringTest(context: Context) {
        val item = runCatching { JSONObject(store(context).getString(TEST, null)!!) }.getOrNull()
        store(context).edit().remove(TEST).apply()
        if (item != null && NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            sound(context, item.put("test", true))
        }
    }

    private fun sound(context: Context, item: JSONObject) {
        // Held until the service ends: the alarm only keeps the phone awake during this call.
        AdhanService.hold(context)
        try {
            val service = Intent(context, AdhanService::class.java)
                .setAction(AdhanService.PLAY)
                .putExtra(AdhanService.ITEM, item.toString())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(service)
            } else {
                context.startService(service)
            }
        } catch (_: RuntimeException) {
            // Android 12 and later refuse it after an alarm that was not exact.
            AdhanService.release()
            record(context, item, if (isBlocked(context)) "blocked" else "played")
            show(context, fallback(context, item))
        }
    }

    @Suppress("MissingPermission")
    fun show(context: Context, notification: Notification) {
        NotificationManagerCompat.from(context).notify(NOTIFICATION, notification)
    }

    /**
     * A group with a summary of its own: without one Android bundles the adhan with the app's other
     * notifications, and Stop is then two taps further away.
     */
    @Suppress("MissingPermission")
    fun showSummary(context: Context, item: JSONObject) {
        NotificationManagerCompat.from(context).notify(
            SUMMARY,
            builder(context, item, playingChannel(context, item.getString("channel")))
                .setGroup(GROUP)
                .setGroupSummary(true)
                .setGroupAlertBehavior(NotificationCompat.GROUP_ALERT_CHILDREN)
                .setOnlyAlertOnce(true)
                .setTimeoutAfter(SHOWN_MS)
                .build(),
        )
    }

    fun hideSummary(context: Context) = NotificationManagerCompat.from(context).cancel(SUMMARY)

    private fun builder(context: Context, item: JSONObject, channel: String) =
        NotificationCompat.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(item.getString("title"))
            .setContentText(item.getString("body"))
            .setCategory(
                // Do not disturb that lets alarms through shows this one too.
                if (item.optBoolean("alarm", true)) {
                    NotificationCompat.CATEGORY_ALARM
                } else {
                    NotificationCompat.CATEGORY_REMINDER
                },
            )
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, PRAYER_LINK))

    /**
     * The channel of the notification that stands while the service plays. High, so that it drops
     * over the screen with its Stop button; without a sound or a vibration of its own.
     */
    private fun playingChannel(context: Context, name: String): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(PLAYING_CHANNEL, name, NotificationManager.IMPORTANCE_HIGH)
            channel.setSound(null, null)
            channel.enableVibration(false)
            context.getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
        return PLAYING_CHANNEL
    }

    /** Whether the user switched the adhan off in the settings of the system. */
    fun isBlocked(context: Context): Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
        context.getSystemService(NotificationManager::class.java)
            ?.getNotificationChannel(PLAYING_CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE

    fun playing(context: Context, item: JSONObject, stop: PendingIntent, dismiss: PendingIntent): Notification =
        builder(context, item, playingChannel(context, item.getString("channel")))
            .setGroup(GROUP)
            .addAction(0, item.getString("stop"), stop)
            .setDeleteIntent(dismiss)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()

    /** What stays after the adhan, or stands for one that came too late. */
    fun quiet(context: Context, item: JSONObject): Notification =
        builder(context, item, playingChannel(context, item.getString("channel")))
            .setOnlyAlertOnce(true)
            .setAutoCancel(true)
            .setTimeoutAfter(SHOWN_MS)
            .build()

    /** The recording as the sound of a notification, which needs no service. */
    fun fallback(context: Context, item: JSONObject): Notification {
        val sound = item.getString("sound")
        // By name: the numbers of resources change from build to build, and a channel keeps this.
        val uri = Uri.parse("android.resource://${context.packageName}/raw/$sound")
        // A channel keeps how it sounds, so each way has its own.
        val alarm = item.optBoolean("alarm", true)
        val id = if (alarm) "${sound}_alarm_v1" else "${sound}_v1"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                id,
                "${item.getString("channel")} · ${item.getString("recording")}",
                NotificationManager.IMPORTANCE_HIGH,
            )
            channel.setSound(uri, attributes(alarm))
            context.getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
        return builder(context, item, id)
            .setSound(uri, if (alarm) AudioManager.STREAM_ALARM else AudioManager.STREAM_NOTIFICATION)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setTimeoutAfter(SHOWN_MS)
            .build()
    }
}

/** The alarm of the next adhan; also sets it again after a restart or an update. */
class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != null) {
            KeepAlive.rearm(context)
        } else if (intent.getBooleanExtra("test", false)) {
            Adhan.ringTest(context.applicationContext)
        } else {
            Adhan.ring(context.applicationContext)
        }
    }
}

/**
 * Plays one adhan and ends. It stops at once by the button of its notification, by dismissing it, by
 * a volume key, by a call and when the phone is made silent.
 */
class AdhanService : Service() {
    companion object {
        const val PLAY = "app.adhkari.android.ADHAN_PLAY"
        private const val STOP = "app.adhkari.android.ADHAN_STOP"
        private const val DISMISS = "app.adhkari.android.ADHAN_DISMISS"
        const val ITEM = "item"

        /** Longer than any of the recordings. */
        private const val AWAKE_MS = 5 * 60_000L

        private var awake: PowerManager.WakeLock? = null

        /** Also read by [Voice], which keeps quiet meanwhile. */
        var isPlaying = false
            private set

        fun hold(context: Context) {
            release()
            awake = context.getSystemService(PowerManager::class.java)
                ?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "adhkari:adhan")
                ?.apply { acquire(AWAKE_MS) }
        }

        fun release() {
            awake?.takeIf { it.isHeld }?.release()
            awake = null
        }
    }

    private var player: MediaPlayer? = null
    private var session: MediaSession? = null
    private var focus: AudioFocusRequest? = null
    private var item: JSONObject? = null
    private var silenced: BroadcastReceiver? = null

    /** Sounds as an alarm does: silent and vibrate do not hold for it. */
    private val alarm get() = item?.optBoolean("alarm", true) ?: true

    private val onFocus = AudioManager.OnAudioFocusChangeListener { change ->
        if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) finish()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            PLAY -> {
                val next = runCatching { JSONObject(intent.getStringExtra(ITEM)!!) }.getOrNull()
                if (next == null) stopSelf() else start(next)
            }
            STOP -> finish()
            DISMISS -> finish(keep = false)
            else -> stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun start(next: JSONObject) {
        stopPlaying()
        item = next
        val notification = Adhan.playing(this, next, command(STOP, 1), command(DISMISS, 2))
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(Adhan.NOTIFICATION, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(Adhan.NOTIFICATION, notification)
            }
        } catch (_: RuntimeException) {
            // The notification sound then, which needs no service.
            val held = heldBack()
            item = null
            Adhan.record(this, next, held ?: "played")
            Adhan.show(this, if (held == null) Adhan.fallback(this, next) else Adhan.quiet(this, next))
            release()
            stopSelf()
            return
        }
        val held = heldBack()
        if (held != null) {
            // The notification of the prayer stays.
            Adhan.record(this, next, held)
            finish()
            return
        }
        Adhan.showSummary(this, next)
        // The adhan wins over a recitation, and over a dhikr being said.
        Audio.interrupt()
        VoicePlayer.stop()
        if (play(next)) {
            Adhan.record(this, next, "played")
        } else {
            Adhan.record(this, next, "failed")
            finish()
        }
    }

    private fun command(action: String, request: Int): PendingIntent = PendingIntent.getService(
        this,
        request,
        Intent(this, AdhanService::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /**
     * Never over a call. As an alarm it follows what do-not-disturb does with alarms: only total
     * silence is sure to hold them back, and in its other settings Android mutes them itself when
     * they are not let through. As a notification: not on a silent phone and not in do-not-disturb.
     */
    private fun maySound(): Boolean = heldBack() == null

    /** Why it may not sound now, by the words of [Adhan.record]; null when it may. */
    private fun heldBack(): String? {
        val audio = getSystemService(AudioManager::class.java) ?: return "failed"
        if (audio.mode != AudioManager.MODE_NORMAL) return "call"
        if (Adhan.isBlocked(this)) return "blocked"
        if (!alarm && audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return "silentPhone"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val filter = getSystemService(NotificationManager::class.java)?.currentInterruptionFilter
            val held = if (alarm) {
                filter == NotificationManager.INTERRUPTION_FILTER_NONE
            } else {
                filter != null && filter != NotificationManager.INTERRUPTION_FILTER_ALL &&
                    filter != NotificationManager.INTERRUPTION_FILTER_UNKNOWN
            }
            if (held) return "dnd"
        }
        return null
    }

    private fun play(next: JSONObject): Boolean {
        val recording = recordingOf(this, next.optString("sound")) ?: return false
        val media = MediaPlayer()
        return try {
            media.setAudioAttributes(Adhan.attributes(alarm))
            resources.openRawResourceFd(recording).use {
                media.setDataSource(it.fileDescriptor, it.startOffset, it.length)
            }
            media.setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            val volume = next.optDouble("volume", 1.0).toFloat()
            media.setVolume(volume, volume)
            media.setOnCompletionListener { finish() }
            media.setOnErrorListener { _, _, _ ->
                finish()
                true
            }
            media.prepare()
            requestFocus()
            listen()
            media.start()
            player = media
            isPlaying = true
            true
        } catch (_: Exception) {
            media.release()
            false
        }
    }

    /**
     * While the session is active, the volume keys come here instead of changing a volume, with the
     * screen off too where the phone allows it. A change of the ringer to silent stops as well.
     */
    private fun listen() {
        session = MediaSession(this, "adhan").apply {
            setPlaybackToRemote(
                object : VolumeProvider(VOLUME_CONTROL_RELATIVE, 1, 0) {
                    override fun onAdjustVolume(direction: Int) {
                        if (direction != 0) finish()
                    }
                },
            )
            setCallback(
                object : MediaSession.Callback() {
                    override fun onPause() = finish()

                    override fun onStop() = finish()
                },
            )
            setPlaybackState(
                PlaybackState.Builder()
                    .setActions(PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_STOP)
                    .setState(PlaybackState.STATE_PLAYING, 0, 1f)
                    .build(),
            )
            isActive = true
        }
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (isInitialStickyBroadcast) return
                // Making the phone silent while it plays means: stop.
                val mode = intent.getIntExtra(AudioManager.EXTRA_RINGER_MODE, AudioManager.RINGER_MODE_NORMAL)
                if (mode != AudioManager.RINGER_MODE_NORMAL || !maySound()) finish()
            }
        }
        val changes = IntentFilter(AudioManager.RINGER_MODE_CHANGED_ACTION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, changes, RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(receiver, changes)
        }
        silenced = receiver
    }

    private fun requestFocus() {
        val audio = getSystemService(AudioManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(Adhan.attributes(alarm))
                .setOnAudioFocusChangeListener(onFocus)
                .build()
            focus = request
            audio.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            val stream = if (alarm) AudioManager.STREAM_ALARM else AudioManager.STREAM_NOTIFICATION
            audio.requestAudioFocus(onFocus, stream, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
    }

    private fun stopPlaying() {
        silenced?.let(::unregisterReceiver)
        silenced = null
        session?.release()
        session = null
        player?.release()
        player = null
        isPlaying = false
        val audio = getSystemService(AudioManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let(audio::abandonAudioFocusRequest)
            focus = null
        } else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(onFocus)
        }
    }

    /** Ends the sound. With [keep] the prayer stays in the shade, without a button. */
    private fun finish(keep: Boolean = true) {
        val last = item
        item = null
        stopPlaying()
        // Updated in place and not posted again, so that it does not drop over the screen twice.
        val stays = keep && last != null
        ServiceCompat.stopForeground(
            this,
            if (stays) ServiceCompat.STOP_FOREGROUND_DETACH else ServiceCompat.STOP_FOREGROUND_REMOVE,
        )
        // Out of the group before its summary goes, which would take it along.
        if (stays) Adhan.show(this, Adhan.quiet(this, last!!))
        Adhan.hideSummary(this)
        stopSelf()
    }

    override fun onDestroy() {
        stopPlaying()
        release()
        super.onDestroy()
    }
}
