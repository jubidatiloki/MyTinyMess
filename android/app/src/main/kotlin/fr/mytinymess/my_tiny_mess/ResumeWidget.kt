package fr.mytinymess.my_tiny_mess

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Widget « Aujourd'hui » : le résumé du jour écrit par l'application. */
class ResumeWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val resume = widgetData.getString("resume", null)
            ?: "Ouvrez My Tiny Mess pour afficher votre journée."
        for (id in appWidgetIds) {
            val vues = RemoteViews(context.packageName, R.layout.resume_widget).apply {
                setTextViewText(R.id.widget_resume, resume)
                // Toucher le widget ouvre l'application.
                setOnClickPendingIntent(
                    R.id.widget_racine,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(id, vues)
        }
    }
}
