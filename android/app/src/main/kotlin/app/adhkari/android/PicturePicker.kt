package app.adhkari.android

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/**
 * A picture the user chooses, for sending to the library. It is decoded and
 * written anew: smaller, upright, and without the place and the camera that a
 * photo carries. Needs no permission.
 */
object PicturePicker {
    private const val REQUEST = 40
    private const val MAX_SIDE = 1600
    private const val MAX_BYTES = 1_400_000

    private var waiting: MethodChannel.Result? = null

    fun pick(activity: Activity, result: MethodChannel.Result) {
        // A second request answers the first with nothing.
        waiting?.success(null)
        waiting = result
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE),
                REQUEST,
            )
        } catch (e: ActivityNotFoundException) {
            waiting = null
            result.error("no_picker", e.message, null)
        }
    }

    /** Whether the result was of this picker. */
    fun onResult(activity: Activity, requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val result = waiting ?: return true
        waiting = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return true
        }
        // Cloud pictures can be slow, so nothing is read on the main thread.
        Thread {
            val bytes = try {
                shrink(activity, uri)
            } catch (e: Exception) {
                null
            } catch (e: OutOfMemoryError) {
                null
            }
            activity.runOnUiThread {
                if (bytes == null) result.error("picture", "Not a usable picture", null) else result.success(bytes)
            }
        }.start()
        return true
    }

    private fun shrink(activity: Activity, uri: Uri): ByteArray? {
        fun <T> read(use: (java.io.InputStream) -> T): T? = activity.contentResolver.openInputStream(uri)?.use(use)

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        read { BitmapFactory.decodeStream(it, null, bounds) }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= MAX_SIDE) sample *= 2
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        val decoded = read { BitmapFactory.decodeStream(it, null, options) } ?: return null

        val orientation = try {
            read { ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL) }
        } catch (e: Exception) {
            null
        }
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.postScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.postRotate(90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.postRotate(270f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
        }
        val scale = minOf(1f, MAX_SIDE.toFloat() / maxOf(decoded.width, decoded.height))
        matrix.postScale(scale, scale)
        var bitmap = Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
        // JPEG has no see-through parts: white behind them, not black.
        if (bitmap.hasAlpha()) {
            val flat = Bitmap.createBitmap(bitmap.width, bitmap.height, Bitmap.Config.ARGB_8888)
            Canvas(flat).apply {
                drawColor(Color.WHITE)
                drawBitmap(bitmap, 0f, 0f, null)
            }
            bitmap = flat
        }
        var quality = 88
        while (true) {
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
            if (out.size() <= MAX_BYTES || quality <= 48) return out.toByteArray()
            quality -= 10
        }
    }
}
