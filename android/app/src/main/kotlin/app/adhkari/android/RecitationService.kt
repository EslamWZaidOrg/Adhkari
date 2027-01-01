package app.adhkari.android

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock

/**
 * Stands while a recitation is there (lib/features/listen): it keeps the app in the foreground so
 * that the sound goes on with the screen off, and shows the controls. The sound itself is [Audio],
 * and every button is carried out by Dart.
 */
class RecitationService : Service() {
    companion object {
        private const val NOTIFICATION = 973
        private const val CHANNEL = "recitation"
        private const val COMMAND = "command"
        private const val PLAY_PAUSE_ACTIONS = PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_STOP or
            PlaybackState.ACTION_SKIP_TO_NEXT or PlaybackState.ACTION_SKIP_TO_PREVIOUS or
            PlaybackState.ACTION_SEEK_TO

        private var now: Map<String, Any>? = null
        private var running: RecitationService? = null

        var isShown = false
            private set

        /** The sound moved, stopped or started: the system player is told where it is. */
        fun refresh() {
            running?.publish()
        }

        /** Shows or updates the controls, or with null ends them. */
        fun show(context: Context, values: Map<String, Any>?) {
            now = values
            isShown = values != null
            val service = running
            if (values == null) {
                service?.end()
            } else if (service != null) {
                service.update()
            } else {
                // Asked for from the screen, while the app is seen.
                val intent = Intent(context, RecitationService::class.java)
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        context.startForegroundService(intent)
                    } else {
                        context.startService(intent)
                    }
                } catch (_: RuntimeException) {
                    // Refused: it plays only while the app is seen.
                }
            }
        }
    }

    private var session: MediaSession? = null
    private var awake: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        prepare()
    }

    /** Also when a new recitation reaches a service that had just ended. */
    private fun prepare() {
        running = this
        if (session != null) return
        session = MediaSession(this, "recitation").apply {
            setCallback(
                object : MediaSession.Callback() {
                    override fun onPlay() = Audio.command("play")

                    override fun onPause() = Audio.command("pause")

                    override fun onSkipToNext() = Audio.command("next")

                    override fun onSkipToPrevious() = Audio.command("previous")

                    override fun onStop() = Audio.command("stop")

                    override fun onSeekTo(pos: Long) = Audio.seekRequest(pos.toInt())

                    override fun onCustomAction(action: String, extras: android.os.Bundle?) = Audio.command(action)
                },
            )
            isActive = true
        }
        awake = getSystemService(PowerManager::class.java)
            ?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "adhkari:recitation")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Every start has to go to the foreground, even one that is already over.
        prepare()
        update()
        val command = intent?.getStringExtra(COMMAND)
        if (command != null) Audio.command(command)
        if (now == null) end()
        return START_NOT_STICKY
    }

    private fun update() {
        val values = now.orEmpty()
        val title = values["title"] as? String ?: ""
        val subtitle = values["subtitle"] as? String ?: ""
        val close = values["close"] as? String ?: ""
        val playing = values["playing"] == true
        publish()
        try {
            val notification = notification(title, subtitle, close, playing)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(NOTIFICATION, notification)
            }
        } catch (_: RuntimeException) {
            end()
            return
        }
        // Also between two surahs, while the next one is asked for.
        if (playing) {
            if (awake?.isHeld == false) awake?.acquire(3 * 60 * 60_000L)
        } else {
            release()
        }
    }

    /**
     * The words, the length and the position of the system player. It counts on by itself from the
     * position, the speed and the moment given here, so this is called only when one of them changes.
     */
    private fun publish() {
        val session = session ?: return
        val values = now ?: return
        val title = values["title"] as? String ?: ""
        val subtitle = values["subtitle"] as? String ?: ""
        val close = values["close"] as? String ?: ""
        val playing = values["playing"] == true
        // A stream may not say its length: then the one Dart knows from the verses, if any.
        val length = Audio.duration?.takeIf { it > 0 } ?: (values["duration"] as? Number)?.toInt()
        val metadata = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, title)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, subtitle)
        if (length != null && length > 0) {
            metadata.putLong(MediaMetadata.METADATA_KEY_DURATION, length.toLong())
        }
        session.setMetadata(metadata.build())
        val state = when {
            !playing -> PlaybackState.STATE_PAUSED
            Audio.loading -> PlaybackState.STATE_BUFFERING
            else -> PlaybackState.STATE_PLAYING
        }
        session.setPlaybackState(
            PlaybackState.Builder()
                .setActions(PLAY_PAUSE_ACTIONS)
                // Android 13 builds its controls from here and not from the notification.
                .addCustomAction("stop", close.ifEmpty { "stop" }, android.R.drawable.ic_menu_close_clear_cancel)
                .setState(
                    state,
                    Audio.position?.toLong() ?: PlaybackState.PLAYBACK_POSITION_UNKNOWN,
                    if (state == PlaybackState.STATE_PLAYING) Audio.rate else 0f,
                    SystemClock.elapsedRealtime(),
                )
                .build(),
        )
    }

    private fun notification(title: String, subtitle: String, close: String, playing: Boolean): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(CHANNEL, getString(R.string.app_name), NotificationManager.IMPORTANCE_LOW)
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val open = PendingIntent.getActivity(
            this,
            0,
            packageManager.getLaunchIntentForPackage(packageName),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setContentIntent(open)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setOngoing(playing)
            .addAction(action(android.R.drawable.ic_media_previous, getString(R.string.recitation_previous), "previous", 1))
            .addAction(
                if (playing) {
                    action(android.R.drawable.ic_media_pause, getString(R.string.recitation_pause), "pause", 2)
                } else {
                    action(android.R.drawable.ic_media_play, getString(R.string.recitation_play), "play", 3)
                },
            )
            .addAction(action(android.R.drawable.ic_media_next, getString(R.string.recitation_next), "next", 4))
            .addAction(action(android.R.drawable.ic_menu_close_clear_cancel, close, "stop", 5))
            .setStyle(
                Notification.MediaStyle()
                    .setMediaSession(session?.sessionToken)
                    .setShowActionsInCompactView(0, 1, 2),
            )
            .build()
    }

    private fun action(icon: Int, name: String, command: String, request: Int): Notification.Action {
        val intent = PendingIntent.getService(
            this,
            request,
            Intent(this, RecitationService::class.java).putExtra(COMMAND, command),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Action.Builder(Icon.createWithResource(this, icon), name, intent)
            .build()
    }

    private fun release() {
        if (awake?.isHeld == true) awake?.release()
    }

    private fun end() {
        @Suppress("DEPRECATION")
        stopForeground(true)
        stopSelf()
        cleanUp()
    }

    private fun cleanUp() {
        if (running === this) running = null
        release()
        session?.release()
        session = null
    }

    /** Swiped away from the recent apps: the app that drives the recitation goes with it. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        now = null
        isShown = false
        Audio.detach()
        end()
    }

    override fun onDestroy() {
        cleanUp()
        super.onDestroy()
    }
}
