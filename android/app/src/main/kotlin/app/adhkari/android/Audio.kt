package app.adhkari.android

import android.annotation.SuppressLint
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import io.flutter.FlutterInjector
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** A recording of the app in res/raw, by the name Dart uses. The list of them is in Dart. */
@SuppressLint("DiscouragedApi")
fun recordingOf(context: Context, name: String?): Int? =
    context.resources.getIdentifier(name ?: "", "raw", context.packageName).takeIf { it != 0 }

/**
 * One MediaPlayer for lib/core/audio.dart. Kept here and not in the activity: to play on with the
 * screen off, [RecitationService] keeps the app in the foreground.
 */
object Audio {
    private var app: Context? = null
    private var channel: MethodChannel? = null
    private var player: MediaPlayer? = null
    private var ready = false
    private var wanted = false
    private var token = 0
    private var focus: AudioFocusRequest? = null
    private var speed = 1f
    private var seekTo = 0

    /** Headphones pulled out must not put the sound on the speaker. */
    private var noisy: BroadcastReceiver? = null

    private val attributes: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()

    private val onFocus = AudioManager.OnAudioFocusChangeListener { change ->
        // A call, the adhan or another app took over.
        if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
            interrupt()
        }
    }

    /** A recitation sounds or is about to: [Voice] keeps quiet. */
    val isBusy: Boolean get() = wanted

    /** Also called by [AdhanService]: the adhan wins over whatever plays. */
    fun interrupt() {
        if (!wanted) return
        pause()
        send("paused")
    }

    /** Where the sound is and how long it is, in milliseconds; null or not positive when unknown. */
    val position: Int? get() = if (ready) player?.currentPosition else null
    val duration: Int? get() = if (ready) player?.duration else null
    val rate: Float get() = speed

    /** Not yet prepared, or waiting for the network. */
    val loading: Boolean get() = !ready || buffering
    private var buffering = false

    /** The bar of the system player was dragged, for Dart to carry out. */
    fun seekRequest(ms: Int) {
        channel?.invokeMethod("seekTo", ms)
    }

    /** A button of the notification or the lock screen, for Dart to carry out. */
    fun command(name: String) {
        channel?.invokeMethod("command", name)
    }

    fun attach(context: Context, messenger: BinaryMessenger) {
        app = context.applicationContext
        channel = MethodChannel(messenger, "adhkari/audio").apply { setMethodCallHandler(::onCall) }
    }

    fun detach() {
        release()
        app?.let { RecitationService.show(it, null) }
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "play" -> result.success(
                play(
                    call.argument<Int>("token")!!,
                    call.argument<String>("kind")!!,
                    call.argument<String>("value")!!,
                    call.argument<Int>("position")!!,
                    call.argument<Double>("volume")!!.toFloat(),
                    call.argument<Double>("speed")?.toFloat() ?: 1f,
                ),
            )
            "speed" -> {
                speed = (call.arguments as Double).toFloat()
                // Setting the speed of a paused player would start it.
                if (ready && player?.isPlaying == true) applySpeed()
                RecitationService.refresh()
                result.success(null)
            }
            "volume" -> {
                val volume = (call.arguments as Double).toFloat()
                player?.setVolume(volume, volume)
                result.success(null)
            }
            "media" -> {
                @Suppress("UNCHECKED_CAST")
                app?.let { RecitationService.show(it, call.arguments as Map<String, Any>?) }
                result.success(null)
            }
            "pause" -> {
                pause()
                RecitationService.refresh()
                result.success(null)
            }
            "resume" -> {
                resume()
                RecitationService.refresh()
                result.success(null)
            }
            "seek" -> {
                seekTo = call.arguments as Int
                if (ready) jump(seekTo)
                result.success(null)
            }
            "stop" -> {
                release()
                result.success(null)
            }
            "position" -> result.success(position)
            "duration" -> result.success(duration)
            else -> result.notImplemented()
        }
    }

    private fun play(next: Int, kind: String, value: String, position: Int, volume: Float, rate: Float): Boolean {
        release()
        speed = rate
        seekTo = position
        val context = app ?: return false
        token = next
        val media = MediaPlayer()
        return try {
            media.setAudioAttributes(attributes)
            when (kind) {
                "bundled" -> context.resources.openRawResourceFd(recordingOf(context, value) ?: return false).use {
                    media.setDataSource(it.fileDescriptor, it.startOffset, it.length)
                }
                "asset" -> context.assets.openFd(
                    FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(value),
                ).use { media.setDataSource(it.fileDescriptor, it.startOffset, it.length) }
                "file" -> media.setDataSource(value)
                "url" -> {
                    require(value.startsWith("https://"))
                    media.setDataSource(context, Uri.parse(value))
                }
                else -> return false
            }
            media.setWakeMode(context, PowerManager.PARTIAL_WAKE_LOCK)
            media.setVolume(volume, volume)
            media.setOnPreparedListener {
                ready = true
                if (seekTo > 0) jump(seekTo)
                if (wanted) start()
                RecitationService.refresh()
            }
            // A jump ends later than it is asked for: only then is the position right.
            media.setOnSeekCompleteListener { RecitationService.refresh() }
            media.setOnInfoListener { _, what, _ ->
                if (what == MediaPlayer.MEDIA_INFO_BUFFERING_START || what == MediaPlayer.MEDIA_INFO_BUFFERING_END) {
                    buffering = what == MediaPlayer.MEDIA_INFO_BUFFERING_START
                    RecitationService.refresh()
                }
                false
            }
            media.setOnCompletionListener {
                release()
                send("completed")
            }
            media.setOnErrorListener { _, _, _ ->
                release()
                send("failed")
                true
            }
            player = media
            wanted = true
            requestFocus(context)
            listenForNoise(context)
            media.prepareAsync()
            true
        } catch (_: Exception) {
            media.release()
            player = null
            false
        }
    }

    private fun pause() {
        wanted = false
        if (ready && player?.isPlaying == true) player?.pause()
    }

    private fun resume() {
        val context = app ?: return
        wanted = true
        requestFocus(context)
        listenForNoise(context)
        if (ready) start()
    }

    private fun start() {
        player?.start()
        applySpeed()
    }

    private fun applySpeed() {
        val media = player ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            media.playbackParams = media.playbackParams.setSpeed(speed)
        } catch (_: RuntimeException) {
            // A phone that cannot keeps the normal speed.
        }
    }

    private fun jump(ms: Int) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            player?.seekTo(ms.toLong(), MediaPlayer.SEEK_CLOSEST)
        } else {
            player?.seekTo(ms)
        }
    }

    private fun listenForNoise(context: Context) {
        if (noisy != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) = interrupt()
        }
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(receiver, filter)
        }
        noisy = receiver
    }

    private fun send(state: String) {
        channel?.invokeMethod("state", mapOf("token" to token, "state" to state))
    }

    private fun release() {
        ready = false
        buffering = false
        wanted = false
        player?.release()
        player = null
        noisy?.let { app?.unregisterReceiver(it) }
        noisy = null
        abandonFocus()
    }

    private fun requestFocus(context: Context) {
        abandonFocus()
        val manager = context.getSystemService(AudioManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(attributes)
                .setOnAudioFocusChangeListener(onFocus)
                .build()
            focus = request
            manager.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            manager.requestAudioFocus(onFocus, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
        }
    }

    private fun abandonFocus() {
        val manager = app?.getSystemService(AudioManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let(manager::abandonAudioFocusRequest)
            focus = null
        } else {
            @Suppress("DEPRECATION")
            manager.abandonAudioFocus(onFocus)
        }
    }
}
