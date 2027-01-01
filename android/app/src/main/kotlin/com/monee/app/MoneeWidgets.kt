package com.monee.app

import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/** Shared storage keys, intents and refresh logic for Monee's home-screen widgets. */
internal object MoneeWidgets {
    const val PREFS = "monee_widget"
    const val REQUEST_OPEN = 2001
    const val REQUEST_ADD = 2002
    const val REQUEST_SCAN = 2003

    fun updateAll(context: Context) {
        MoneeWidgetProvider.updateAll(context)
        MoneeScanPayWidgetProvider.updateAll(context)
        MoneeAccountsWidgetProvider.updateAll(context)
    }

    fun openApp(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return pending(context, REQUEST_OPEN, intent)
    }

    fun action(context: Context, requestCode: Int, action: String): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            this.action = action
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return pending(context, requestCode, intent)
    }

    private fun pending(context: Context, requestCode: Int, intent: Intent): PendingIntent {
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
