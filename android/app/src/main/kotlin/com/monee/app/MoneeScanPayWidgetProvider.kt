package com.monee.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews

/** Home-screen widget that opens Monee's UPI QR scanner directly. */
class MoneeScanPayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (widgetId in appWidgetIds) render(context, appWidgetManager, widgetId)
    }

    companion object {
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, MoneeScanPayWidgetProvider::class.java)
            )
            for (id in ids) render(context, manager, id)
        }

        private fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_scan_pay)
            val scan = MoneeWidgets.action(
                context,
                MoneeWidgets.REQUEST_SCAN,
                MainActivity.ACTION_SCAN_PAY
            )
            views.setOnClickPendingIntent(R.id.widget_scan_pay_root, scan)
            views.setOnClickPendingIntent(R.id.widget_scan_pay_action, scan)
            manager.updateAppWidget(widgetId, views)
        }
    }
}
