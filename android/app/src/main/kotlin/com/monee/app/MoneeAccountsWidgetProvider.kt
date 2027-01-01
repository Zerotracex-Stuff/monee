package com.monee.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray

/** Home-screen widget listing up to four account balances at a glance. */
class MoneeAccountsWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (widgetId in appWidgetIds) render(context, appWidgetManager, widgetId)
    }

    companion object {
        private val ROW_IDS = intArrayOf(
            R.id.widget_account_row_1,
            R.id.widget_account_row_2,
            R.id.widget_account_row_3,
            R.id.widget_account_row_4
        )
        private val NAME_IDS = intArrayOf(
            R.id.widget_account_name_1,
            R.id.widget_account_name_2,
            R.id.widget_account_name_3,
            R.id.widget_account_name_4
        )
        private val BALANCE_IDS = intArrayOf(
            R.id.widget_account_balance_1,
            R.id.widget_account_balance_2,
            R.id.widget_account_balance_3,
            R.id.widget_account_balance_4
        )
        private val DOT_IDS = intArrayOf(
            R.id.widget_account_dot_1,
            R.id.widget_account_dot_2,
            R.id.widget_account_dot_3,
            R.id.widget_account_dot_4
        )

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, MoneeAccountsWidgetProvider::class.java)
            )
            for (id in ids) render(context, manager, id)
        }

        private fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
            val prefs = context.getSharedPreferences(MoneeWidgets.PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.widget_accounts)
            val accounts = try {
                JSONArray(prefs.getString("accounts", "[]"))
            } catch (e: Exception) {
                JSONArray()
            }
            for (index in ROW_IDS.indices) {
                val item = accounts.optJSONObject(index)
                if (item == null) {
                    views.setViewVisibility(ROW_IDS[index], View.GONE)
                    continue
                }
                views.setViewVisibility(ROW_IDS[index], View.VISIBLE)
                views.setTextViewText(NAME_IDS[index], item.optString("name", "Account"))
                views.setTextViewText(BALANCE_IDS[index], item.optString("balance", "••••"))
                val color = item.optLong("color", 0xFF2EC4A0L).toInt()
                views.setInt(DOT_IDS[index], "setColorFilter", color)
            }
            views.setViewVisibility(
                R.id.widget_accounts_empty,
                if (accounts.length() == 0) View.VISIBLE else View.GONE
            )
            views.setOnClickPendingIntent(R.id.widget_accounts_root, MoneeWidgets.openApp(context))
            views.setOnClickPendingIntent(
                R.id.widget_accounts_add,
                MoneeWidgets.action(context, MoneeWidgets.REQUEST_ADD, MainActivity.ACTION_QUICK_ADD)
            )
            manager.updateAppWidget(widgetId, views)
        }
    }
}
