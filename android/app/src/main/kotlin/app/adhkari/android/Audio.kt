package app.adhkari.android

import android.annotation.SuppressLint
import android.content.Context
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
 * One MediaPlayer for lib/core/audio.dart. Kept here and not in the activity, so that playing on in
 * the background only needs a service that holds on to it.
 */
object Audio {
    private var app: Context? = null
    private var channel: MethodChannel? = null
    private var player: MediaPlayer? = null
    private var ready = false
    private var wanted = false
    private var token = 0
    private var focus: AudioFocusRequest? = null

    private val attributes: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()

    private val onFocus = AudioManager.OnAudioFocusChangeListener { change ->
        // A call or another app took over.
        if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
            pause()
            send("paused")
        }
    }

    fun attach(context: Context, messenger: BinaryMessenger) {
        app = context.applicationContext
        channel = MethodChannel(messenger, "adhkari/audio").apply { setMethodCallHandler(::onCall) }
    }

    fun detach() {
        release()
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
                ),
            )
            "pause" -> {
                pause()
                result.success(null)
            }
            "resume" -> {
                resume()
                result.success(null)
            }
            "seek" -> {
                if (ready) player?.seekTo(call.arguments as Int)
                result.success(null)
            }
            "stop" -> {
                release()
                result.success(null)
            }
            "position" -> result.success(if (ready) player?.currentPosition else null)
            "duration" -> result.success(if (ready) player?.duration else null)
            else -> result.notImplemented()
        }
    }

    private fun play(next: Int, kind: String, value: String, position: Int, volume: Float): Boolean {
        release()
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
                if (position > 0) it.seekTo(position)
                if (wanted) it.start()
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
        if (ready) player?.start()
    }

    private fun send(state: String) {
        channel?.invokeMethod("state", mapOf("token" to token, "state" to state))
    }

    private fun release() {
        ready = false
        wanted = false
        player?.release()
        player = null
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
