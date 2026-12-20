package com.mahmudjon.consist

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class ConsistWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { update(context, manager, it) }
    }

    companion object {
        fun update(context: Context, manager: AppWidgetManager, id: Int) {
            val prefs = context.getSharedPreferences("consist_widget", Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.consist_widget)
            views.setTextViewText(R.id.widget_today, prefs.getString("todayLabel", "СЕГОДНЯ"))
            views.setTextViewText(R.id.widget_progress_label, prefs.getString("progressLabel", "Задачи выполнены"))
            views.setTextViewText(R.id.widget_progress, prefs.getString("progress", "0/0"))
            views.setTextViewText(R.id.widget_task_label, prefs.getString("taskLabel", "СЛЕДУЮЩАЯ ЗАДАЧА"))
            views.setTextViewText(R.id.widget_task, prefs.getString("task", "Открой Consist"))
            views.setProgressBar(R.id.widget_bar, 100, prefs.getInt("percent", 0), false)
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (launch != null) {
                val pending = PendingIntent.getActivity(context, 0, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                views.setOnClickPendingIntent(R.id.widget_root, pending)
            }
            manager.updateAppWidget(id, views)
        }
    }
}