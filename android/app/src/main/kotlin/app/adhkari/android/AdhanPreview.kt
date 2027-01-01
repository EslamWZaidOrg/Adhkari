package app.adhkari.android

import android.content.Context
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build

/**
 * Plays a recording on the screen of the adhan exactly as it will sound at the time of a prayer: the
 * same stream and the same volume. [done] is told when it ends by itself.
 */
class AdhanPreview(private val context: Context, private val done: () -> Unit) {
    private var player: MediaPlayer? = null
    private var focus: AudioFocusRequest? = null

    fun start(sound: String, volume: Float, alarm: Boolean): Boolean {
        stop()
        val recording = recordingOf(context, sound) ?: return false
        val media = MediaPlayer()
        return try {
            media.setAudioAttributes(Adhan.attributes(alarm))
            context.resources.openRawResourceFd(recording).use {
                media.setDataSource(it.fileDescriptor, it.startOffset, it.length)
            }
            media.setVolume(volume, volume)
            media.setOnCompletionListener {
                stop()
                done()
            }
            media.prepare()
            // A recitation pauses meanwhile.
            requestFocus(alarm)
            media.start()
            player = media
            true
        } catch (_: Exception) {
            media.release()
            false
        }
    }

    fun stop() {
        player?.release()
        player = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let { context.getSystemService(AudioManager::class.java)?.abandonAudioFocusRequest(it) }
            focus = null
        }
    }

    private fun requestFocus(alarm: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(Adhan.attributes(alarm))
            .build()
        focus = request
        context.getSystemService(AudioManager::class.java)?.requestAudioFocus(request)
    }
}
