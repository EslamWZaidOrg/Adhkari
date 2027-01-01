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
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.GregorianCalendar
import java.util.Locale
import java.util.TimeZone

/**
 * The dhikr that is spoken through the day, and the spoken prayer time. What to say and when is
 * settled in Dart (lib/features/reminders/voice); here it is kept, one alarm is set for the next one,
 * and it is shown and said. The times of the dhikr are worked out here from the pace and the hours,
 * as voice_plan.dart does, so that they go on while the app is closed: change both together.
 */
object Voice {
    private const val STORE = "voice"
    private const val KEY = "config"
    private const val DONE_DHIKR = "doneDhikr"
    private const val DONE_PRAYER = "donePrayer"

    /** The last one that was due, and what became of it. Read by [KeepAlive]. */
    const val LAST_AT = "lastAt"
    const val LAST_RESULT = "lastResult"

    /** Also in neither of the id ranges of lib/features/reminders. One each, so a new one replaces. */
    const val DHIKR = 975
    const val PRAYER = 976

    private const val DHIKR_CHANNEL = "voice_dhikr_v1"
    private const val PRAYER_CHANNEL = "voice_prayer_v1"

    /** Later than this the moment has passed. Also in voice_config.dart. */
    private const val LATE_MS = 10 * 60_000L

    /** Nothing is said for so long after a prayer time begins. Also in voice_plan.dart. */
    private const val QUIET_MS = 10 * 60_000L

    /** The dhikr shows for a moment; the prayer stays as long as its notification of a tone. */
    private const val DHIKR_SHOWN_MS = 2 * 60_000L
    private const val PRAYER_SHOWN_MS = 45 * 60_000L

    /** 2000-01-01 in days since 1970-01-01. */
    private const val DAYS_TO_2000 = 10957L

    fun attach(context: Context, messenger: BinaryMessenger) {
        val channel = MethodChannel(messenger, "adhkari/voice")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> VoiceFiles.hasArabic(context) { result.success(mapOf("arabic" to it)) }
                "plan" -> {
                    plan(context, call.arguments<Map<String, Any>>().orEmpty())
                    result.success(null)
                }
                "preview" -> preview(
                    context,
                    call.argument<String>("key").orEmpty(),
                    call.argument<String>("text").orEmpty(),
                    call.argument<Double>("volume")?.toFloat() ?: 1f,
                    { channel.invokeMethod("previewDone", null) },
                    { result.success(it) },
                )
                "stopPreview" -> {
                    VoicePlayer.stop()
                    result.success(null)
                }
                "tryNow" -> result.success(tryNow(context, JSONObject(call.arguments<Map<String, Any>>().orEmpty())))
                "install" -> {
                    install(context)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun store(context: Context) = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)

    /** "said", or why not: the words of voiceHeldBack in lib/features/always. */
    fun record(context: Context, result: String) {
        store(context).edit().putLong(LAST_AT, System.currentTimeMillis()).putString(LAST_RESULT, result).apply()
    }

    private fun config(context: Context): JSONObject = runCatching {
        JSONObject(store(context).getString(KEY, "{}")!!)
    }.getOrDefault(JSONObject())

    private fun objects(items: JSONArray?): List<JSONObject> =
        (0 until (items?.length() ?: 0)).map { items!!.getJSONObject(it) }

    private fun plan(context: Context, values: Map<String, Any>) {
        val next = JSONObject()
        for ((key, value) in values) next.put(key, JSONObject.wrap(value))
        store(context).edit().putString(KEY, next.toString()).apply()
        scheduleNext(context)
        // Rendered ahead, so that the alarm finds the files.
        val phrases = objects(next.optJSONArray("prayers")) +
            (if (next.optBoolean("enabled") && next.optBoolean("speak", true)) {
                objects(next.optJSONArray("phrases"))
            } else {
                emptyList()
            })
        if (phrases.isNotEmpty()) {
            VoiceFiles.ensure(context, phrases.map { it.getString("key") to it.getString("text") }) {}
        }
    }

    /** What was handled up to. A clock that was turned back must not hold everything up. */
    private fun done(context: Context, key: String): Long {
        val at = store(context).getLong(key, 0)
        // An alarm may come a moment early, so a little of the future is fine.
        return if (at > System.currentTimeMillis() + 60_000) 0 else at
    }

    /** The first time of the dhikr after [after], with its place in the endless row of times. */
    private fun nextSlot(config: JSONObject, after: Long): Pair<Long, Long>? {
        val every = config.optInt("every")
        val from = config.optInt("from")
        val to = config.optInt("to")
        if (!config.optBoolean("enabled") || every <= 0 || from >= to) return null
        val minutes = (from..to step every).toList()
        val quiet = config.optJSONArray("quiet")
        val starts = (0 until (quiet?.length() ?: 0)).map { quiet!!.getLong(it) }
        // Some days ahead, should a whole day fall into quiet times.
        for (ahead in 0..3) {
            for ((slot, minute) in minutes.withIndex()) {
                val day = Calendar.getInstance().apply {
                    timeInMillis = after
                    add(Calendar.DAY_OF_MONTH, ahead)
                    set(Calendar.HOUR_OF_DAY, minute / 60)
                    set(Calendar.MINUTE, minute % 60)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                val at = day.timeInMillis
                if (at <= after || starts.any { at >= it && at - it < QUIET_MS }) continue
                val date = GregorianCalendar(TimeZone.getTimeZone("UTC")).apply {
                    clear()
                    set(day.get(Calendar.YEAR), day.get(Calendar.MONTH), day.get(Calendar.DAY_OF_MONTH))
                }
                val number = (date.timeInMillis / 86_400_000L - DAYS_TO_2000) * minutes.size + slot
                return at to number
            }
        }
        return null
    }

    private fun nextDhikr(context: Context, config: JSONObject): Long? = nextSlot(
        config,
        maxOf(done(context, DONE_DHIKR), System.currentTimeMillis() - 60_000),
    )?.first

    private fun waitingPrayers(context: Context, config: JSONObject): List<JSONObject> {
        val now = System.currentTimeMillis()
        val done = done(context, DONE_PRAYER)
        return objects(config.optJSONArray("prayers"))
            .filter { it.getLong("at") > done && now - it.getLong("at") < LATE_MS }
    }

    private fun intent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, VoiceReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** One alarm, for the soonest of the dhikr and the prayers. */
    fun scheduleNext(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val config = config(context)
        val next = listOfNotNull(
            nextDhikr(context, config),
            waitingPrayers(context, config).minOfOrNull { it.getLong("at") },
        ).minOrNull()
        if (next == null) {
            alarms.cancel(intent(context))
            return
        }
        try {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
                // Not an alarm clock: the phone must not show every dhikr as its next alarm.
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, intent(context))
                return
            }
        } catch (_: SecurityException) {
            // Taken back just now.
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, intent(context))
    }

    /** The alarm: what is due now, then the alarm of the next one. */
    fun ring(context: Context, pending: BroadcastReceiver.PendingResult) {
        val config = config(context)
        val now = System.currentTimeMillis() + 5_000
        val prayer = waitingPrayers(context, config)
            .filter { it.getLong("at") <= now }
            .maxByOrNull { it.getLong("at") }
        prayer?.let { store(context).edit().putLong(DONE_PRAYER, it.getLong("at")).apply() }
        var dhikr: Pair<Long, Long>? = null
        var after = maxOf(done(context, DONE_DHIKR), System.currentTimeMillis() - LATE_MS)
        while (true) {
            val slot = nextSlot(config, after)?.takeIf { it.first <= now } ?: break
            dhikr = slot
            after = slot.first
        }
        dhikr?.let { store(context).edit().putLong(DONE_DHIKR, it.first).apply() }
        scheduleNext(context)

        val item = when {
            prayer != null -> prayerItem(config, prayer)
            dhikr != null -> dhikrItem(config, dhikr.second)
            else -> null
        }
        if (item == null) {
            pending.finish()
            return
        }
        if (!notify(context, item)) {
            val off = !NotificationManagerCompat.from(context).areNotificationsEnabled()
            record(context, if (off) "notifications" else "busy")
            pending.finish()
            return
        }
        say(context, item, pending)
    }

    private fun dhikrItem(config: JSONObject, number: Long): JSONObject? {
        val phrases = objects(config.optJSONArray("phrases"))
        if (phrases.isEmpty()) return null
        return JSONObject(phrases[(number % phrases.size).toInt()].toString())
            .put("speak", config.optBoolean("speak", true))
            .put("volume", config.optDouble("volume", 1.0))
            .put("channel", config.optString("channel"))
    }

    private fun prayerItem(config: JSONObject, prayer: JSONObject): JSONObject =
        JSONObject(prayer.toString())
            .put("prayer", true)
            .put("speak", true)
            .put("channel", config.optString("prayerChannel"))

    private fun idOf(item: JSONObject) = if (item.optBoolean("prayer")) PRAYER else DHIKR

    /** A call, a recitation or the adhan: nothing is to come in between. */
    private fun busy(context: Context): Boolean {
        val audio = context.getSystemService(AudioManager::class.java) ?: return true
        return audio.mode != AudioManager.MODE_NORMAL || Audio.isBusy || AdhanService.isPlaying
    }

    /** As a notification sounds: not on a silent or vibrating phone and not in do-not-disturb. */
    fun maySound(context: Context, item: JSONObject): Boolean = heldBack(context, item) == null

    /** Why it is shown without a sound now, by the words of [record]; null when it may sound. */
    private fun heldBack(context: Context, item: JSONObject): String? {
        val audio = context.getSystemService(AudioManager::class.java) ?: return "failed"
        if (busy(context)) return "busy"
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return "silentPhone"
        if (audio.getStreamVolume(AudioManager.STREAM_NOTIFICATION) == 0) return "volume"
        // Not over the music or the video of another app. The prayer time is worth it.
        if (!item.optBoolean("prayer") && audio.isMusicActive) return "media"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val manager = context.getSystemService(NotificationManager::class.java)
            val filter = manager?.currentInterruptionFilter
            if (filter != null && filter != NotificationManager.INTERRUPTION_FILTER_ALL &&
                filter != NotificationManager.INTERRUPTION_FILTER_UNKNOWN
            ) {
                return "dnd"
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = context.getSystemService(NotificationManager::class.java)
                ?.getNotificationChannel(channelId(item))
            if (channel?.importance == NotificationManager.IMPORTANCE_NONE) return "blocked"
        }
        return null
    }

    private fun channelId(item: JSONObject) = if (item.optBoolean("prayer")) PRAYER_CHANNEL else DHIKR_CHANNEL

    /** The notification, which has no sound of its own: the voice is played beside it. */
    fun notification(context: Context, item: JSONObject): Notification {
        val prayer = item.optBoolean("prayer")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId(item),
                item.optString("channel").ifEmpty { item.optString("title") },
                // High, so that it drops over the screen for a moment.
                NotificationManager.IMPORTANCE_HIGH,
            )
            channel.setSound(null, null)
            channel.enableVibration(false)
            context.getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
        val text = item.optString(if (prayer) "body" else "text")
        val link = Uri.parse(if (prayer) "adhkari://prayer" else "adhkari://dhikr/${item.optString("id")}")
        return NotificationCompat.Builder(context, channelId(item))
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(item.optString("title"))
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setContentIntent(HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, link))
            .setGroup(channelId(item))
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setTimeoutAfter(if (prayer) item.optLong("shown", PRAYER_SHOWN_MS) else DHIKR_SHOWN_MS)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
    }

    /** False when nothing was shown. */
    @Suppress("MissingPermission")
    private fun notify(context: Context, item: JSONObject): Boolean {
        val notifications = NotificationManagerCompat.from(context)
        if (!notifications.areNotificationsEnabled()) return false
        // A dhikr waits for another time; the time of a prayer is still shown.
        if (!item.optBoolean("prayer") && busy(context)) return false
        // Taken down first, so that the new one drops over the screen again.
        notifications.cancel(idOf(item))
        notifications.notify(idOf(item), notification(context, item))
        return true
    }

    /** Says it by a short service, or from the alarm itself when Android refuses one. */
    private fun say(context: Context, item: JSONObject, pending: BroadcastReceiver.PendingResult?) {
        // Only shown, by the user's own choice.
        if (!item.optBoolean("speak", true)) {
            pending?.finish()
            return
        }
        val held = heldBack(context, item)
        if (held != null) {
            record(context, held)
            pending?.finish()
            return
        }
        VoiceService.hold(context)
        try {
            val service = Intent(context, VoiceService::class.java).putExtra(VoiceService.ITEM, item.toString())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(service)
            } else {
                context.startService(service)
            }
            pending?.finish()
        } catch (_: RuntimeException) {
            // Android 12 and later refuse it after an alarm that was not exact.
            VoiceService.release()
            speak(context, item) { pending?.finish() }
        }
    }

    /** Plays the voice of [item]; [done] is called once, at the end or when there is none. */
    fun speak(context: Context, item: JSONObject, done: () -> Unit) {
        val key = item.getString("key")
        val text = item.getString("text")
        val volume = item.optDouble("volume", 1.0).toFloat()
        VoiceFiles.ensure(context, listOf(key to text)) {
            // Rendering takes a moment, in which a call may have come.
            val held = heldBack(context, item)
            if (held != null) {
                record(context, held)
                done()
                return@ensure
            }
            if (VoicePlayer.play(context, key, text, volume, AudioAttributes.USAGE_NOTIFICATION, done)) {
                record(context, "said")
                return@ensure
            }
            // No Arabic voice: the calm tone of the app rather than silence.
            val tone = recordingOf(context, if (item.optBoolean("prayer")) "prayer_tone" else "adhkar_tone")
            if (tone != null && VoicePlayer.playRaw(context, tone, volume, done)) {
                record(context, "noVoice")
            } else {
                record(context, "failed")
                done()
            }
        }
    }

    private fun preview(
        context: Context,
        key: String,
        text: String,
        volume: Float,
        done: () -> Unit,
        answer: (Boolean) -> Unit,
    ) {
        VoicePlayer.stop()
        VoiceFiles.ensure(context, listOf(key to text)) {
            // Asked for by a tap: it follows the volume of media, also on a silent phone.
            answer(VoicePlayer.play(context, key, text, volume, AudioAttributes.USAGE_MEDIA, done))
        }
    }

    private fun tryNow(context: Context, values: JSONObject): String {
        if (busy(context) || !notify(context, values)) return "blocked"
        if (!values.optBoolean("speak", true)) return "ok"
        if (!maySound(context, values)) return "quiet"
        val key = values.getString("key")
        val text = values.getString("text")
        var answer = "ok"
        if (VoiceFiles.source(context, key, text) == null && VoiceFiles.knownArabic == false) answer = "noVoice"
        say(context, values, null)
        return answer
    }

    private fun install(context: Context) {
        val intents = listOf(
            Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
            Intent("com.android.settings.TTS_SETTINGS"),
            Intent(Settings.ACTION_SETTINGS),
        )
        for (intent in intents) {
            val opened = runCatching { context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
            if (opened.isSuccess) break
        }
        VoiceFiles.knownArabic = null
    }
}

/** The sound of each phrase: a bundled recording of a person, else the voice of the phone. */
object VoiceFiles {
    /** Longer than any engine needs for a short phrase. */
    private const val TIMEOUT_MS = 8_000L

    private val main = Handler(Looper.getMainLooper())

    /** What the last look found; null before one. */
    var knownArabic: Boolean? = null

    private fun safe(key: String) = key.lowercase(Locale.ROOT).replace(Regex("[^a-z0-9_]"), "_")

    /** A recording is a file res/raw/voice_<key>; see docs/VOICE.md. */
    private fun bundled(context: Context, key: String): Int? = recordingOf(context, "voice_${safe(key)}")

    private fun rendered(context: Context, key: String, text: String) =
        File(File(context.filesDir, "voice"), "${safe(key)}-${Integer.toHexString(text.hashCode())}.wav")

    /** A resource number or a file, or null while there is neither. */
    fun source(context: Context, key: String, text: String): Any? =
        bundled(context, key) ?: rendered(context, key, text).takeIf { it.length() > 0 }

    /** An engine with an Arabic voice of the phone itself, or null. The caller shuts it down. */
    private fun engine(context: Context, done: (TextToSpeech?) -> Unit) {
        var tts: TextToSpeech? = null
        var answered = false
        val answer = { ready: Boolean ->
            if (!answered) {
                answered = true
                val usable = ready && tts?.let(::useArabic) == true
                knownArabic = usable
                if (!usable) tts?.shutdown()
                done(if (usable) tts else null)
            }
        }
        // Posted, so that tts is set by the time it is read.
        tts = TextToSpeech(context.applicationContext) { status ->
            main.post { answer(status == TextToSpeech.SUCCESS) }
        }
        main.postDelayed({ answer(false) }, TIMEOUT_MS)
    }

    /** Only a voice that works without the network: no text leaves the phone. */
    private fun useArabic(tts: TextToSpeech): Boolean = runCatching {
        val voices = tts.voices.orEmpty()
        if (voices.isEmpty()) {
            val arabic = Locale("ar")
            tts.isLanguageAvailable(arabic) >= TextToSpeech.LANG_AVAILABLE &&
                tts.setLanguage(arabic) >= TextToSpeech.LANG_AVAILABLE
        } else {
            val voice = voices
                .filter {
                    it.locale.language == "ar" && !it.isNetworkConnectionRequired &&
                        TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
                }
                .maxByOrNull { it.quality }
            voice != null && tts.setVoice(voice) == TextToSpeech.SUCCESS
        }
    }.getOrDefault(false)

    fun hasArabic(context: Context, done: (Boolean) -> Unit) = engine(context) {
        it?.shutdown()
        done(it != null)
    }

    /** Renders those that have no sound yet. [done] comes on the main thread, also after a failure. */
    fun ensure(context: Context, phrases: List<Pair<String, String>>, done: () -> Unit) {
        val missing = phrases.distinct().filter { (key, text) -> source(context, key, text) == null }
        if (missing.isEmpty()) {
            done()
            return
        }
        engine(context) { tts ->
            if (tts == null) {
                done()
            } else {
                render(context, tts, missing, 0, done)
            }
        }
    }

    private fun render(
        context: Context,
        tts: TextToSpeech,
        phrases: List<Pair<String, String>>,
        index: Int,
        done: () -> Unit,
    ) {
        if (index == phrases.size) {
            tts.shutdown()
            done()
            return
        }
        val (key, text) = phrases[index]
        val file = rendered(context, key, text)
        file.parentFile?.mkdirs()
        // Written aside and moved, so that a half file is never played.
        val part = File(file.parentFile, "${file.name}.${System.nanoTime()}.part")
        var finished = false
        val next = { ok: Boolean ->
            if (!finished) {
                finished = true
                if (ok && part.length() > 0) part.renameTo(file) else part.delete()
                render(context, tts, phrases, index + 1, done)
            }
        }
        tts.setOnUtteranceProgressListener(
            object : UtteranceProgressListener() {
                private fun end(id: String?, ok: Boolean) {
                    if (id == part.name) main.post { next(ok) }
                }

                override fun onStart(utteranceId: String?) {}

                override fun onDone(utteranceId: String?) = end(utteranceId, true)

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) = end(utteranceId, false)
            },
        )
        if (tts.synthesizeToFile(text, null, part, part.name) != TextToSpeech.SUCCESS) {
            main.post { next(false) }
        } else {
            main.postDelayed({ next(false) }, TIMEOUT_MS)
        }
    }
}

/** One short sound at a time. */
object VoicePlayer {
    private var player: MediaPlayer? = null
    private var ended: (() -> Unit)? = null
    private var focus: AudioFocusRequest? = null
    private var audio: AudioManager? = null

    private fun attributes(usage: Int) = AudioAttributes.Builder()
        .setUsage(usage)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    fun play(context: Context, key: String, text: String, volume: Float, usage: Int, done: () -> Unit): Boolean =
        when (val source = VoiceFiles.source(context, key, text)) {
            is Int -> start(context, volume, usage, done) { media ->
                context.resources.openRawResourceFd(source).use {
                    media.setDataSource(it.fileDescriptor, it.startOffset, it.length)
                }
            }
            is File -> start(context, volume, usage, done) { it.setDataSource(source.absolutePath) }
            else -> false
        }

    fun playRaw(context: Context, resource: Int, volume: Float, done: () -> Unit): Boolean =
        start(context, volume, AudioAttributes.USAGE_NOTIFICATION, done) { media ->
            context.resources.openRawResourceFd(resource).use {
                media.setDataSource(it.fileDescriptor, it.startOffset, it.length)
            }
        }

    private fun start(
        context: Context,
        volume: Float,
        usage: Int,
        done: () -> Unit,
        load: (MediaPlayer) -> Unit,
    ): Boolean {
        stop()
        val media = MediaPlayer()
        return try {
            media.setAudioAttributes(attributes(usage))
            load(media)
            media.setWakeMode(context.applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            media.setVolume(volume, volume)
            media.setOnCompletionListener { stop() }
            media.setOnErrorListener { _, _, _ ->
                stop()
                true
            }
            media.prepare()
            requestFocus(context, usage)
            media.start()
            player = media
            ended = done
            true
        } catch (_: Exception) {
            media.release()
            false
        }
    }

    private fun requestFocus(context: Context, usage: Int) {
        val manager = context.getSystemService(AudioManager::class.java) ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(attributes(usage))
            .build()
        audio = manager
        focus = request
        manager.requestAudioFocus(request)
    }

    /** Ends the sound, and tells who waits for its end. */
    fun stop() {
        player?.release()
        player = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let { audio?.abandonAudioFocusRequest(it) }
        }
        focus = null
        val waiting = ended
        ended = null
        waiting?.invoke()
    }
}

/** The alarm of the next one; also sets it again after a restart or an update. */
class VoiceReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != null) {
            Voice.scheduleNext(context)
        } else {
            Voice.ring(context.applicationContext, goAsync())
        }
    }
}

/**
 * Says one phrase and ends. Its notification is the one of the dhikr or the prayer itself, which
 * stays for a moment after the service.
 */
class VoiceService : Service() {
    companion object {
        const val ITEM = "item"

        /** No phrase is as long. */
        private const val LIMIT_MS = 20_000L

        private var awake: PowerManager.WakeLock? = null

        fun hold(context: Context) {
            release()
            awake = context.getSystemService(PowerManager::class.java)
                ?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "adhkari:voice")
                ?.apply { acquire(LIMIT_MS) }
        }

        fun release() {
            awake?.takeIf { it.isHeld }?.release()
            awake = null
        }
    }

    private val handler = Handler(Looper.getMainLooper())

    /** The start that is being said: a later one takes over, and the earlier end is not its own. */
    private var latest = 0

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val item = runCatching { JSONObject(intent!!.getStringExtra(ITEM)!!) }.getOrNull()
        if (item == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        latest = startId
        val id = if (item.optBoolean("prayer")) Voice.PRAYER else Voice.DHIKR
        val notification = Voice.notification(this, item)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(id, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(id, notification)
            }
        } catch (_: RuntimeException) {
            // The notification is there already, without its words being said.
            Voice.record(this, "failed")
            release()
            stopSelf()
            return START_NOT_STICKY
        }
        handler.removeCallbacksAndMessages(null)
        handler.postDelayed({ end(startId, id, item) }, LIMIT_MS)
        Voice.speak(this, item) { handler.post { end(startId, id, item) } }
        return START_NOT_STICKY
    }

    @Suppress("MissingPermission")
    private fun end(startId: Int, id: Int, item: JSONObject) {
        if (startId != latest) return
        latest = 0
        handler.removeCallbacksAndMessages(null)
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_DETACH)
        // Posted again without the service, so that it goes away by itself.
        val notifications = NotificationManagerCompat.from(this)
        if (notifications.areNotificationsEnabled()) {
            notifications.notify(id, Voice.notification(this, item))
        }
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        release()
        super.onDestroy()
    }
}
