package app.adhkari.android

import android.app.AlarmManager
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
 * (lib/features/reminders/adhan_plan.dart). Here they are kept, one exact alarm is set for the next
 * one, and it starts a short foreground service that plays the whole recording.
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

    fun attach(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "adhkari/adhan").setMethodCallHandler { call, result ->
            when (call.method) {
                "plan" -> {
                    plan(context, call.arguments<List<Map<String, Any>>>().orEmpty())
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

    private fun plan(context: Context, items: List<Map<String, Any>>) {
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

    /** One alarm, for the soonest one still to come. */
    fun scheduleNext(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val intent = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, AdhanReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val next = waiting(context).minOfOrNull { it.getLong("at") }
        if (next == null) {
            alarms.cancel(intent)
            return
        }
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        try {
            if (exact) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, intent)
                return
            }
        } catch (_: SecurityException) {
            // Taken back just now.
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, intent)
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
        val item = take(context)
        scheduleNext(context)
        if (item == null || !NotificationManagerCompat.from(context).areNotificationsEnabled()) return
        if (System.currentTimeMillis() - item.getLong("at") > LATE_MS) {
            show(context, quiet(context, item))
            return
        }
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
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("adhkari://prayer"),
                ),
            )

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
    private fun fallback(context: Context, item: JSONObject): Notification {
        val sound = item.getString("sound")
        // By name: the numbers of resources change from build to build, and a channel keeps this.
        val uri = Uri.parse("android.resource://${context.packageName}/raw/$sound")
        val id = "${sound}_v1"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                id,
                "${item.getString("channel")} · ${item.getString("recording")}",
                NotificationManager.IMPORTANCE_HIGH,
            )
            channel.setSound(
                uri,
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).build(),
            )
            context.getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
        return builder(context, item, id)
            .setSound(uri, AudioManager.STREAM_NOTIFICATION)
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
            Adhan.scheduleNext(context)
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

    private val attributes: AudioAttributes = AudioAttributes.Builder()
        // The stream of notifications: silent, vibrate and do-not-disturb hold for it.
        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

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
            finish()
            return
        }
        if (!maySound()) {
            finish()
            return
        }
        Adhan.showSummary(this, next)
        // The adhan wins over a recitation.
        Audio.interrupt()
        if (!play(next)) finish()
    }

    private fun command(action: String, request: Int): PendingIntent = PendingIntent.getService(
        this,
        request,
        Intent(this, AdhanService::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** Not on a silent phone, not in do-not-disturb and not over a call. */
    private fun maySound(): Boolean {
        val audio = getSystemService(AudioManager::class.java) ?: return false
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL || audio.mode != AudioManager.MODE_NORMAL) {
            return false
        }
        if (Adhan.isBlocked(this)) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val filter = getSystemService(NotificationManager::class.java)?.currentInterruptionFilter
            if (filter != null && filter != NotificationManager.INTERRUPTION_FILTER_ALL &&
                filter != NotificationManager.INTERRUPTION_FILTER_UNKNOWN
            ) {
                return false
            }
        }
        return true
    }

    private fun play(next: JSONObject): Boolean {
        val recording = recordingOf(this, next.optString("sound")) ?: return false
        val media = MediaPlayer()
        return try {
            media.setAudioAttributes(attributes)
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
                if (!isInitialStickyBroadcast && !maySound()) finish()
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
                .setAudioAttributes(attributes)
                .setOnAudioFocusChangeListener(onFocus)
                .build()
            focus = request
            audio.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(onFocus, AudioManager.STREAM_NOTIFICATION, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
    }

    private fun stopPlaying() {
        silenced?.let(::unregisterReceiver)
        silenced = null
        session?.release()
        session = null
        player?.release()
        player = null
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
