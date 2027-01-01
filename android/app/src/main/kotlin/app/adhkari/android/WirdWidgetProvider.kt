package app.adhkari.android

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONException
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * Shows the wird of the current time. The data comes from lib/features/widget/home_widget_sync.dart.
 * The wird is chosen here because the time of day changes while the app is closed.
 */
class WirdWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        KeepAlive.rearm(context)
        val views = try {
            widgetData.getString("wird", null)?.let { draw(context, JSONObject(it)) }
        } catch (_: JSONException) {
            null
        } ?: empty(context)
        appWidgetIds.forEach { appWidgetManager.updateAppWidget(it, views) }
    }

    private fun empty(context: Context) = RemoteViews(context.packageName, R.layout.wird_widget).apply {
        setTextViewText(R.id.widget_title, context.getString(R.string.widget_empty))
        setViewVisibility(R.id.widget_progress, View.GONE)
        setViewVisibility(R.id.widget_action, View.GONE)
        setViewVisibility(R.id.widget_khatma, View.GONE)
        setOnClickPendingIntent(
            R.id.widget_root,
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
        )
    }

    private fun draw(context: Context, data: JSONObject): RemoteViews? {
        val now = Calendar.getInstance()
        val minute = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val dayFormat = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        // The same rules as AppSettings.boundsAt and DayBounds in lib/core.
        val byPrayer = data.optJSONObject("days")?.optJSONArray(dayFormat.format(now.time))
        val morning = byPrayer?.getInt(0) ?: data.getInt("morning_start")
        val evening = byPrayer?.getInt(1) ?: data.getInt("evening_start")
        val preferred = when {
            minute < morning || minute >= data.getInt("sleep_start") -> listOf("sleep", "evening", "morning")
            minute < evening -> listOf("morning", "evening")
            else -> listOf("evening", "morning")
        }
        val wirds = data.getJSONObject("wirds")
        val kind = preferred.firstOrNull(wirds::has) ?: return null
        val wird = wirds.getJSONObject(kind)

        if (minute < morning) now.add(Calendar.DAY_OF_MONTH, -1)
        val today = dayFormat.format(now.time)
        val progress = data.getJSONObject("progress").optJSONObject(kind)?.takeIf { data.getString("day") == today }
        val done = progress?.optInt("done") ?: 0
        val total = progress?.optInt("total") ?: wird.getInt("full_total")
        val completed = progress?.optBoolean("completed") == true && (done == 0 || done == total)
        val started = progress?.optBoolean("started") == true && !completed

        // Today's part of the khatma, or a general word on a day the app has not seen.
        val khatma = data.optJSONObject("khatma")?.takeIf { today >= it.getString("from") }
        val khatmaLine = khatma?.getString(if (khatma.getString("day") == today) "text" else "later")

        fun number(value: Int): String {
            val text = value.toString()
            return if (data.getBoolean("eastern_digits")) text.map { '٠' + (it - '0') }.joinToString("") else text
        }
        return RemoteViews(context.packageName, R.layout.wird_widget).apply {
            setTextViewText(R.id.widget_title, wird.getString(if (completed) "done_text" else "name"))
            setTextViewText(
                R.id.widget_progress,
                data.getString(if (started) "progress_text" else "size_text")
                    .replace("%1", number(if (started) done else total))
                    .replace("%2", number(total)),
            )
            setViewVisibility(R.id.widget_progress, if (completed) View.GONE else View.VISIBLE)
            setTextViewText(R.id.widget_action, data.getString(if (started) "resume" else "start"))
            setViewVisibility(R.id.widget_action, if (completed) View.GONE else View.VISIBLE)
            setTextViewText(R.id.widget_khatma, khatmaLine.orEmpty())
            setViewVisibility(R.id.widget_khatma, if (khatmaLine == null) View.GONE else View.VISIBLE)
            setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("adhkari://session/$kind"),
                ),
            )
        }
    }
}
