package app.adhkari.android

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.view.KeyEvent
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException

/** The Android side of lib/core/platform.dart. */
class MainActivity : FlutterActivity() {
    private companion object {
        const val SAVE_FILE = 1
        const val OPEN_FILE = 2
        const val MAX_FILE_BYTES = 10 * 1024 * 1024

        // WhatsApp, then its business edition.
        const val WHATSAPP = "com.whatsapp"
        const val WHATSAPP_BUSINESS = "com.whatsapp.w4b"
    }

    private var channel: MethodChannel? = null
    private var compass: Compass? = null
    private var compassChannel: EventChannel? = null
    private var capturesVolumeKeys = false
    private var fileResult: MethodChannel.Result? = null
    private var contentToSave: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "adhkari/platform").apply {
            setMethodCallHandler(::onCall)
        }
        compass = Compass(applicationContext)
        compassChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, "adhkari/compass")
        compassChannel?.setStreamHandler(compass)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        compassChannel?.setStreamHandler(null)
        compassChannel = null
        compass?.stop()
        compass = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "keepScreenOn" -> {
                val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                if (call.arguments as Boolean) window.addFlags(flag) else window.clearFlags(flag)
                result.success(null)
            }
            "captureVolumeKeys" -> {
                capturesVolumeKeys = call.arguments as Boolean
                result.success(null)
            }
            "composeEmail" -> result.success(
                tryStart(
                    // The mailto: scheme limits the choice to email apps.
                    Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:")).apply {
                        putExtra(Intent.EXTRA_EMAIL, arrayOf(call.argument<String>("to")))
                        putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject"))
                        putExtra(Intent.EXTRA_TEXT, call.argument<String>("body"))
                    },
                ),
            )
            // The system chooser; the app needs no permission for it.
            "shareText" -> result.success(
                tryStart(
                    Intent.createChooser(
                        Intent(Intent.ACTION_SEND)
                            .setType("text/plain")
                            .putExtra(Intent.EXTRA_TEXT, call.arguments as String),
                        null,
                    ),
                ),
            )
            "shareImage" -> shareImage(
                call.argument<ByteArray>("bytes")!!,
                call.argument<String>("package"),
                result,
            )
            "openLink" -> result.success(
                tryStart(Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String))),
            )
            "openBatterySettings" -> result.success(
                tryStart(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) ||
                    tryStart(
                        Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", packageName, null),
                        ),
                    ),
            )
            "saveFile" -> {
                contentToSave = call.argument<String>("content")
                pickFile(
                    Intent(Intent.ACTION_CREATE_DOCUMENT)
                        .setType("application/json")
                        .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name")),
                    SAVE_FILE,
                    result,
                )
            }
            // Some file apps do not recognise JSON files, so all types are offered.
            "openFile" -> pickFile(Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*"), OPEN_FILE, result)
            else -> result.notImplemented()
        }
    }

    /** Answers "opened", "notInstalled" or "failed". */
    private fun shareImage(bytes: ByteArray, target: String?, result: MethodChannel.Result) {
        Thread {
            try {
                val folder = File(cacheDir, "share")
                folder.mkdirs()
                folder.listFiles()?.forEach { it.delete() }
                // A new name, so that no app shows an older picture it remembers.
                val file = File(folder, "adhkari-${System.currentTimeMillis()}.png")
                file.writeBytes(bytes)
                val uri = FileProvider.getUriForFile(this, "$packageName.share", file)
                runOnUiThread { result.success(send(uri, target)) }
            } catch (e: Exception) {
                runOnUiThread { result.success("failed") }
            }
        }.start()
    }

    private fun send(uri: Uri, target: String?): String {
        val intent = Intent(Intent.ACTION_SEND)
            .setType("image/png")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        // Lets the permission reach the app that is picked in the chooser.
        intent.clipData = ClipData.newRawUri(null, uri)
        return try {
            if (target == null) {
                val chooser = Intent.createChooser(intent, null)
                if (tryStart(chooser)) "opened" else "failed"
            } else {
                val targets = if (target == WHATSAPP) listOf(WHATSAPP, WHATSAPP_BUSINESS) else listOf(target)
                if (targets.any { tryStart(Intent(intent).setPackage(it)) }) "opened" else "notInstalled"
            }
        } catch (_: SecurityException) {
            "failed"
        }
    }

    private fun tryStart(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    private fun pickFile(intent: Intent, request: Int, result: MethodChannel.Result) {
        if (fileResult != null) {
            result.error("busy", "A file picker is already open", null)
            return
        }
        try {
            startActivityForResult(intent.addCategory(Intent.CATEGORY_OPENABLE), request)
            fileResult = result
        } catch (e: ActivityNotFoundException) {
            result.error("no_picker", e.message, null)
        }
    }

    @Deprecated("FlutterActivity has no result API replacement")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE_FILE && requestCode != OPEN_FILE) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = fileResult ?: return
        val content = contentToSave
        fileResult = null
        contentToSave = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(if (requestCode == SAVE_FILE) false else null)
            return
        }
        // Cloud storage can be slow, so files are not touched on the main thread.
        Thread {
            try {
                val value: Any = if (requestCode == SAVE_FILE) write(uri, content!!) else read(uri)
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error("file", e.message, null) }
            }
        }.start()
    }

    private fun write(uri: Uri, content: String): Boolean {
        // "wt" cuts off the rest of a longer file that is being replaced.
        val stream = contentResolver.openOutputStream(uri, "wt") ?: throw IOException("Cannot open file")
        stream.use { it.write(content.toByteArray()) }
        return true
    }

    private fun read(uri: Uri): String {
        val stream = contentResolver.openInputStream(uri) ?: throw IOException("Cannot open file")
        val bytes = ByteArrayOutputStream()
        stream.use {
            val buffer = ByteArray(16 * 1024)
            while (true) {
                val length = it.read(buffer)
                if (length < 0) break
                bytes.write(buffer, 0, length)
                if (bytes.size() > MAX_FILE_BYTES) throw IOException("File is too large")
            }
        }
        return bytes.toString("UTF-8")
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val isVolumeKey = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        if (!capturesVolumeKeys || !isVolumeKey) return super.dispatchKeyEvent(event)
        // Holding the button down counts once.
        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
            channel?.invokeMethod("volumeKey", null)
        }
        return true
    }
}
