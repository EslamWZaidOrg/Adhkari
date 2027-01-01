package app.adhkari.android

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context

/**
 * Every few hours: sets the alarms of the adhan and the spoken dhikr again, asks the library what is new, and plans the reminders of the coming days, so that
 * they do not run out when the app is not opened. The work is in Dart: refreshInBackground in lib/main.dart.
 *
 * It does not ask Android to wait for a network, which would need another permission. Without one the
 * question fails quietly and is asked again next time.
 */
class LibraryNewsJob : JobService() {
    companion object {
        private const val ID = 1
        private const val PERIOD_MS = 3 * 60 * 60 * 1000L
        private const val TIMEOUT_MS = 90_000L

        /** Survives a restart of the phone. Leaves a job that is already there alone. */
        fun schedule(context: Context) {
            val jobs = context.getSystemService(JobScheduler::class.java) ?: return
            if (jobs.getPendingJob(ID)?.intervalMillis == PERIOD_MS) return
            jobs.schedule(
                JobInfo.Builder(ID, ComponentName(context, LibraryNewsJob::class.java))
                    .setPeriodic(PERIOD_MS)
                    .setPersisted(true)
                    .build(),
            )
        }
    }

    private var work: BackgroundDart? = null

    override fun onStartJob(params: JobParameters): Boolean {
        // Also the watchdog: the next alarms are set again from what is kept.
        KeepAlive.rearm(this)
        if (MainActivity.isVisible) {
            // The app does its own work while it is used. Tried again a little later.
            jobFinished(params, true)
            return true
        }
        work = BackgroundDart(this, "refreshInBackground", TIMEOUT_MS) {
            work = null
            jobFinished(params, false)
        }
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        work?.cancel()
        work = null
        return true
    }
}
