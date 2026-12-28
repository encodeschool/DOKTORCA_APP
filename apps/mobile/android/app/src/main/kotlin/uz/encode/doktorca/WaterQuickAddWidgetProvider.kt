package uz.encode.doktorca

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.NumberFormat

class WaterQuickAddWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val water = widgetData.getInt("waterTodayMl", 0).coerceAtLeast(0)
        val goal = widgetData.getInt("waterGoalMl", 2000).coerceAtLeast(1)
        val title = widgetData.getString("waterQuickAddTitle", null) ?: "Hydration"
        val button = widgetData.getString("waterQuickAddButton", null) ?: "+250 ml water"
        val ready = widgetData.getString("waterQuickAddReady", null)
            ?: "Tap to log a glass of water"
        val status = widgetData.getString("waterQuickAddStatus", null) ?: ready
        val progress = water.coerceAtMost(goal)

        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.water_quick_add_widget).apply {
                setTextViewText(R.id.water_quick_title, title)
                setTextViewText(
                    R.id.water_quick_value,
                    "${NumberFormat.getIntegerInstance().format(water)} / " +
                        "${NumberFormat.getIntegerInstance().format(goal)} ml",
                )
                setProgressBar(R.id.water_quick_progress, goal, progress, false)
                setTextViewText(R.id.water_quick_status, status)
                setTextViewText(R.id.water_quick_button, button)
                setOnClickPendingIntent(
                    R.id.water_quick_button,
                    HomeWidgetBackgroundIntent.getBroadcast(
                        context,
                        Uri.parse("doktorca://water/add?ml=250"),
                    ),
                )
                setOnClickPendingIntent(
                    R.id.water_quick_container,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
