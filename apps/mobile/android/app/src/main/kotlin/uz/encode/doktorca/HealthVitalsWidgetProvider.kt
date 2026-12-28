package uz.encode.doktorca

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class HealthVitalsWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val noReading = widgetData.getString("vitalsWidgetNoReading", null) ?: "—"
        val lastPacket =
            (widgetData.all["wearableUpdatedAt"] as? Number)?.toLong() ?: 0L
        val packetIsRecent =
            System.currentTimeMillis() - lastPacket < 120_000L
        val isLive = widgetData.getBoolean("wearableConnected", false) && packetIsRecent
        val pulse = bestValue(widgetData, "livePulse", "dbPulse", isLive, noReading)
        val oxygen = bestValue(widgetData, "liveOxygen", "dbOxygen", isLive, noReading)
        val temperature =
            bestValue(widgetData, "liveTemperature", "dbTemperature", isLive, noReading)
        val ecg = if (isLive) {
            widgetData.getString("liveEcg", null).orEmpty().ifBlank { noReading }
        } else {
            noReading
        }
        val title = widgetData.getString("vitalsWidgetTitle", null) ?: "Health readings"
        val status = widgetData.getString(
            if (isLive) "vitalsWidgetLive" else "vitalsWidgetSaved",
            null,
        ) ?: if (isLive) "Live" else "Last saved"

        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.health_vitals_widget).apply {
                setTextViewText(R.id.widget_vitals_title, title)
                setTextViewText(R.id.widget_vitals_status, status)
                setTextViewText(
                    R.id.widget_pulse_label,
                    widgetData.getString("vitalsWidgetPulse", null) ?: "Pulse",
                )
                setTextViewText(R.id.widget_pulse_value, pulse)
                setTextViewText(
                    R.id.widget_oxygen_label,
                    widgetData.getString("vitalsWidgetOxygen", null) ?: "Oxygen",
                )
                setTextViewText(R.id.widget_oxygen_value, oxygen)
                setTextViewText(
                    R.id.widget_temperature_label,
                    widgetData.getString("vitalsWidgetTemperature", null) ?: "Temp.",
                )
                setTextViewText(R.id.widget_temperature_value, temperature)
                setTextViewText(
                    R.id.widget_pressure_label,
                    widgetData.getString("vitalsWidgetPressure", null) ?: "Pressure",
                )
                setTextViewText(
                    R.id.widget_pressure_value,
                    widgetData.getString("dbPressure", null) ?: noReading,
                )
                setTextViewText(
                    R.id.widget_glucose_label,
                    widgetData.getString("vitalsWidgetGlucose", null) ?: "Glucose",
                )
                setTextViewText(
                    R.id.widget_glucose_value,
                    widgetData.getString("dbGlucose", null) ?: noReading,
                )
                setTextViewText(
                    R.id.widget_ecg_label,
                    widgetData.getString("vitalsWidgetEcg", null) ?: "ECG",
                )
                setTextViewText(R.id.widget_ecg_value, ecg)
                setTextViewText(
                    R.id.widget_ecg_hint,
                    widgetData.getString("vitalsWidgetEcgHint", null)
                        ?: "Voltage sample only. Not a diagnostic ECG tracing.",
                )
                setOnClickPendingIntent(
                    R.id.widget_vitals_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    private fun bestValue(
        widgetData: SharedPreferences,
        liveKey: String,
        savedKey: String,
        useLive: Boolean,
        noReading: String,
    ): String {
        val live = if (useLive) widgetData.getString(liveKey, null).orEmpty() else ""
        return live.ifBlank {
            widgetData.getString(savedKey, null).orEmpty().ifBlank { noReading }
        }
    }
}
