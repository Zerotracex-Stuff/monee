package com.monee.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews

/** Home-screen widget showing the masked or visible total balance with quick add and Scan & pay buttons. */
class MoneeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (widgetId in appWidgetIds) render(context, appWidgetManager, widgetId)
    }

    companion object {
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, MoneeWidgetProvider::class.java)
            )
            for (id in ids) render(context, manager, id)
        }

        private fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
            val prefs = context.getSharedPreferences(MoneeWidgets.PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.widget_monee)
            views.setTextViewText(R.id.widget_label, prefs.getString("label", "Total balance"))
            views.setTextViewText(R.id.widget_balance, prefs.getString("balance", "••••"))
            views.setTextViewText(
                R.id.widget_subtitle,
                prefs.getString("subtitle", "Tap to add a transaction")
            )
            views.setOnClickPendingIntent(R.id.widget_root, MoneeWidgets.openApp(context))
            views.setOnClickPendingIntent(
                R.id.widget_add,
                MoneeWidgets.action(context, MoneeWidgets.REQUEST_ADD, MainActivity.ACTION_QUICK_ADD)
            )
            views.setOnClickPendingIntent(
                R.id.widget_scan,
                MoneeWidgets.action(context, MoneeWidgets.REQUEST_SCAN, MainActivity.ACTION_SCAN_PAY)
            )
            manager.updateAppWidget(widgetId, views)
        }
    }
}
