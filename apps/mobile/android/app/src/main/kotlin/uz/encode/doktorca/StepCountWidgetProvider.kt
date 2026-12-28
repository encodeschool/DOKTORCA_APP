package uz.encode.doktorca

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.NumberFormat

class StepCountWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val steps = widgetData.getInt("stepsToday", 0)
        val goal = widgetData.getInt("stepGoal", 4000).coerceAtLeast(1)
        val numberFormat = NumberFormat.getIntegerInstance()
        val stepsLabel = widgetData.getString("stepsLabel", null) ?: "Steps today"
        val goalLabel = widgetData.getString("goalLabel", null) ?: "Daily target"
        val stepsUnit = widgetData.getString("stepsUnitLabel", null) ?: "steps"
        val dailyTitle = widgetData.getString("dailyWidgetTitle", null) ?: "Daily wellness"
        val waterLabel = widgetData.getString("waterWidgetLabel", null) ?: "Water today"
        val waterUnit = widgetData.getString("waterWidgetUnit", null) ?: "ml"
        val water = widgetData.getInt("waterTodayMl", 0).coerceAtLeast(0)
        val waterGoal = widgetData.getInt("waterGoalMl", 2000).coerceAtLeast(1)

        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.step_count_widget).apply {
                setTextViewText(R.id.widget_daily_title, dailyTitle)
                setTextViewText(R.id.widget_steps_label, stepsLabel)
                setTextViewText(R.id.widget_steps_count, numberFormat.format(steps))
                setTextViewText(
                    R.id.widget_goal,
                    "$goalLabel: ${numberFormat.format(goal)} $stepsUnit",
                )
                setProgressBar(R.id.widget_progress, goal, steps.coerceAtMost(goal), false)
                setTextViewText(R.id.widget_water_label, waterLabel)
                setTextViewText(
                    R.id.widget_water_value,
                    "${numberFormat.format(water)} / ${numberFormat.format(waterGoal)} $waterUnit",
                )
                setProgressBar(
                    R.id.widget_water_progress,
                    waterGoal,
                    water.coerceAtMost(waterGoal),
                    false,
                )
                setOnClickPendingIntent(
                    R.id.widget_container,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
