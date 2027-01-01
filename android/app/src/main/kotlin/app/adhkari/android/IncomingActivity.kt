package app.adhkari.android

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Receives a wird or khatma link or a shared text, and hands it to MainActivity.
 * It draws nothing. The text is untrusted: it is cut short here and only read
 * for a code by lib/core/wird_code.dart and khatma_code.dart.
 */
class IncomingActivity : Activity() {
    companion object {
        private const val ACTION = "app.adhkari.android.INCOMING"
        private const val EXTRA = "text"

        // One more than the Dart side reads, so that it can say "too long".
        private const val MAX_LENGTH = 20001

        /** The text of an intent that this activity sent, or null. */
        fun textOf(intent: Intent): String? = try {
            if (intent.action == ACTION) intent.getStringExtra(EXTRA)?.take(MAX_LENGTH) else null
        } catch (_: RuntimeException) {
            null
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val old = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        val text = if (savedInstanceState != null || old) null else received()
        if (text != null) {
            startActivity(
                Intent(this, MainActivity::class.java)
                    .setAction(ACTION)
                    .putExtra(EXTRA, text.take(MAX_LENGTH))
                    .addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP,
                    ),
            )
        }
        finish()
    }

    // A broken parcel from another app must not crash anything.
    private fun received(): String? = try {
        when (intent.action) {
            Intent.ACTION_VIEW -> intent.dataString
            Intent.ACTION_SEND -> intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            else -> null
        }
    } catch (_: RuntimeException) {
        null
    }
}
