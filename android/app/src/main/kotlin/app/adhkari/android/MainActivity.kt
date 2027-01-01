package app.adhkari.android

import android.annotation.TargetApi
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.MediaStore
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
    companion object {
        /** Whether the user sees the app now. Read on the main thread. */
        var isVisible = false
            private set

        private const val SAVE_FILE = 1
        private const val OPEN_FILE = 2
        private const val SAVE_IMAGE = 3
        private const val MAX_FILE_BYTES = 10 * 1024 * 1024

        // WhatsApp, then its business edition.
        private const val WHATSAPP = "com.whatsapp"
        private const val WHATSAPP_BUSINESS = "com.whatsapp.w4b"
    }

    private var channel: MethodChannel? = null
    private var compass: Compass? = null
    private var compassChannel: EventChannel? = null
    private var location: DeviceLocation? = null
    private var locationChannel: MethodChannel? = null
    private var capturesVolumeKeys = false
    private var fileResult: MethodChannel.Result? = null
    private var bytesToSave: ByteArray? = null

    // A link or text that IncomingActivity brought, until Dart takes it.
    private var incoming: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity, or one opened from the recent apps, gets the
        // old intent again.
        if (savedInstanceState == null && intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) {
            incoming = IncomingActivity.textOf(intent)
        }
        LibraryNewsJob.schedule(this)
    }

    /** Back from the first screen must not end a recitation with the activity. */
    override fun popSystemNavigator(): Boolean = RecitationService.isShown && moveTaskToBack(true)

    override fun onStart() {
        super.onStart()
        isVisible = true
    }

    override fun onStop() {
        isVisible = false
        super.onStop()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val text = IncomingActivity.textOf(intent) ?: return
        incoming = text
        channel?.invokeMethod("incoming", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        PlannedAlarms(applicationContext).attach(flutterEngine.dartExecutor.binaryMessenger)
        Popups.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        Adhan.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        Voice.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        KeepAlive.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        LockCard.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        Audio.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "adhkari/platform").apply {
            setMethodCallHandler(::onCall)
        }
        compass = Compass(applicationContext)
        compassChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, "adhkari/compass")
        compassChannel?.setStreamHandler(compass)
        location = DeviceLocation(this)
        locationChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "adhkari/location")
        locationChannel?.setMethodCallHandler { call, result -> location?.onCall(call, result) }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        Audio.detach()
        channel?.setMethodCallHandler(null)
        channel = null
        compassChannel?.setStreamHandler(null)
        compassChannel = null
        compass?.stop()
        compass = null
        location?.stop()
        location = null
        locationChannel?.setMethodCallHandler(null)
        locationChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (location?.onPermission(requestCode) == true) return
        // The plugins ask for their own permissions.
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "takeIncoming" -> {
                result.success(incoming)
                incoming = null
            }
            "vibrate" -> {
                vibrate(call.arguments as Boolean)
                result.success(null)
            }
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
            // What the library keeps: never part of a backup.
            "libraryDir" -> result.success(File(noBackupFilesDir, "library").absolutePath)
            "recitationsDir" -> result.success(File(noBackupFilesDir, "recitations").absolutePath)
            "shareImages" -> shareImages(
                call.argument<List<ByteArray>>("images")!!,
                call.argument<String>("package"),
                call.argument<String>("text"),
                result,
            )
            "installedPackages" -> result.success(
                (call.arguments as List<*>).filterIsInstance<String>().filter(::isInstalled),
            )
            "appIcon" -> appIcon(call.arguments as String, result)
            "installSource" -> try {
                result.success(installer())
            } catch (e: Exception) {
                result.error("source", e.message, null)
            }
            "saveImage" -> saveImage(
                call.argument<ByteArray>("bytes")!!,
                call.argument<String>("name")!!,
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
            "ignoresBatteryLimits" -> result.success(
                (getSystemService(POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(packageName),
            )
            "saveFile" -> {
                pickFile(
                    Intent(Intent.ACTION_CREATE_DOCUMENT)
                        .setType("application/json")
                        .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name")),
                    SAVE_FILE,
                    result,
                    call.argument<String>("content")!!.toByteArray(),
                )
            }
            // Some file apps do not recognise JSON files, so all types are offered.
            "openFile" -> pickFile(Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*"), OPEN_FILE, result)
            "pickPicture" -> PicturePicker.pick(this, result)
            else -> result.notImplemented()
        }
    }

    /** A tick for a count, a longer one for the last of a dhikr. Not tied to the touch setting. */
    private fun vibrate(strong: Boolean) {
        @Suppress("DEPRECATION")
        val vibrator = getSystemService(VIBRATOR_SERVICE) as? Vibrator ?: return
        val ms = if (strong) 120L else 35L
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(ms)
        }
    }

    /** Answers "opened", "notInstalled" or "failed". */
    private fun shareImages(images: List<ByteArray>, target: String?, text: String?, result: MethodChannel.Result) {
        Thread {
            try {
                val folder = File(cacheDir, "share")
                folder.mkdirs()
                folder.listFiles()?.forEach { it.delete() }
                // New names, so that no app shows an older picture it remembers.
                val now = System.currentTimeMillis()
                val uris = images.mapIndexed { index, bytes ->
                    val file = File(folder, "adhkari-$now-${index + 1}.png")
                    file.writeBytes(bytes)
                    FileProvider.getUriForFile(this, "$packageName.share", file)
                }
                runOnUiThread { result.success(send(ArrayList(uris), target, text)) }
            } catch (e: Exception) {
                runOnUiThread { result.success("failed") }
            }
        }.start()
    }

    private fun send(uris: ArrayList<Uri>, target: String?, text: String?): String {
        val intent = if (uris.size == 1) {
            Intent(Intent.ACTION_SEND).putExtra(Intent.EXTRA_STREAM, uris[0])
        } else {
            Intent(Intent.ACTION_SEND_MULTIPLE).putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
        }
        intent.setType("image/png").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        if (text != null) intent.putExtra(Intent.EXTRA_TEXT, text)
        // Lets the permission reach the app that is picked in the chooser.
        val clip = ClipData.newRawUri(null, uris[0])
        for (uri in uris.drop(1)) clip.addItem(ClipData.Item(uri))
        intent.clipData = clip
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

    /** The package that installed the app, or null. Only a coarse kind of it is ever sent. */
    private fun installer(): String? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        packageManager.getInstallSourceInfo(packageName).installingPackageName
    } else {
        @Suppress("DEPRECATION")
        packageManager.getInstallerPackageName(packageName)
    }

    private fun isInstalled(name: String): Boolean = try {
        @Suppress("DEPRECATION")
        packageManager.getPackageInfo(name, 0)
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }

    /** The icon of an installed app as a PNG, or null. No logo of it is shipped with this app. */
    private fun appIcon(name: String, result: MethodChannel.Result) {
        Thread {
            val png = try {
                val side = 144
                val bitmap = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
                val icon = packageManager.getApplicationIcon(name)
                icon.setBounds(0, 0, side, side)
                icon.draw(Canvas(bitmap))
                val bytes = ByteArrayOutputStream()
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, bytes)
                bytes.toByteArray()
            } catch (e: Exception) {
                // Not installed, among other things.
                null
            }
            runOnUiThread { result.success(png) }
        }.start()
    }

    /** Answers "saved", "cancelled" or "failed". */
    private fun saveImage(bytes: ByteArray, name: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            // Writing to the gallery would need a permission, so the user picks the place.
            pickFile(
                Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .setType("image/png")
                    .putExtra(Intent.EXTRA_TITLE, name),
                SAVE_IMAGE,
                result,
                bytes,
            )
            return
        }
        Thread {
            val saved = try {
                addToGallery(bytes, name)
            } catch (e: Exception) {
                false
            }
            runOnUiThread { result.success(if (saved) "saved" else "failed") }
        }.start()
    }

    /** Android 10 and later need no permission to add a picture of one's own. */
    @TargetApi(Build.VERSION_CODES.Q)
    private fun addToGallery(bytes: ByteArray, name: String): Boolean {
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, name)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/Adhkari")
            // Hidden from other apps until it is whole.
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values) ?: return false
        try {
            write(uri, bytes)
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
        return true
    }

    private fun tryStart(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    private fun pickFile(
        intent: Intent,
        request: Int,
        result: MethodChannel.Result,
        bytes: ByteArray? = null,
    ) {
        if (fileResult != null) {
            result.error("busy", "A file picker is already open", null)
            return
        }
        try {
            startActivityForResult(intent.addCategory(Intent.CATEGORY_OPENABLE), request)
            fileResult = result
            bytesToSave = bytes
        } catch (e: ActivityNotFoundException) {
            result.error("no_picker", e.message, null)
        }
    }

    @Deprecated("FlutterActivity has no result API replacement")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (PicturePicker.onResult(this, requestCode, resultCode, data)) return
        if (requestCode != SAVE_FILE && requestCode != OPEN_FILE && requestCode != SAVE_IMAGE) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = fileResult ?: return
        val bytes = bytesToSave
        fileResult = null
        bytesToSave = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(
                when (requestCode) {
                    SAVE_FILE -> false
                    SAVE_IMAGE -> "cancelled"
                    else -> null
                },
            )
            return
        }
        // Cloud storage can be slow, so files are not touched on the main thread.
        Thread {
            try {
                val value: Any = when (requestCode) {
                    SAVE_FILE -> write(uri, bytes!!)
                    SAVE_IMAGE -> {
                        write(uri, bytes!!)
                        "saved"
                    }
                    else -> read(uri)
                }
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error("file", e.message, null) }
            }
        }.start()
    }

    private fun write(uri: Uri, content: ByteArray): Boolean {
        // "wt" cuts off the rest of a longer file that is being replaced.
        val stream = contentResolver.openOutputStream(uri, "wt") ?: throw IOException("Cannot open file")
        stream.use { it.write(content) }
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
