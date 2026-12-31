package com.monee.app

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject

data class ReminderItem(
    val id: Int,
    val title: String,
    val body: String,
    val whenMillis: Long
)

/**
 * Schedules local bill reminders with AlarmManager and remembers them in
 * SharedPreferences so they can be restored after a reboot or app update.
 * Uses inexact, doze-friendly alarms, which need no exact-alarm permission.
 */
object ReminderScheduler {
    private const val PREFS = "monee_reminders"
    private const val KEY_ITEMS = "items"

    fun sync(context: Context, raw: List<Map<String, Any?>>) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        for (old in load(context)) cancel(context, manager, old.id)
        val now = System.currentTimeMillis()
        val fresh = raw.mapNotNull { map ->
            val id = (map["id"] as? Number)?.toInt() ?: return@mapNotNull null
            val title = map["title"] as? String ?: return@mapNotNull null
            val body = map["body"] as? String ?: ""
            val whenMillis = (map["when"] as? Number)?.toLong() ?: return@mapNotNull null
            if (whenMillis <= now) null else ReminderItem(id, title, body, whenMillis)
        }
        save(context, fresh)
        for (item in fresh) schedule(context, manager, item)
    }

    fun rescheduleStored(context: Context) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        val now = System.currentTimeMillis()
        for (item in load(context)) {
            if (item.whenMillis > now) schedule(context, manager, item)
        }
    }

    private fun schedule(context: Context, manager: AlarmManager?, item: ReminderItem) {
        if (manager == null) return
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            putExtra("id", item.id)
            putExtra("title", item.title)
            putExtra("body", item.body)
        }
        val pending = PendingIntent.getBroadcast(
            context,
            item.id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, item.whenMillis, pending)
        } catch (e: SecurityException) {
            // Ignore; the next sync will try again.
        }
    }

    private fun cancel(context: Context, manager: AlarmManager?, id: Int) {
        if (manager == null) return
        val pending = PendingIntent.getBroadcast(
            context,
            id,
            Intent(context, ReminderReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        manager.cancel(pending)
        pending.cancel()
    }

    private fun load(context: Context): List<ReminderItem> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_ITEMS, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            (0 until array.length()).mapNotNull { index ->
                val o = array.getJSONObject(index)
                ReminderItem(
                    o.getInt("id"),
                    o.getString("title"),
                    o.optString("body"),
                    o.getLong("when")
                )
            }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun save(context: Context, items: List<ReminderItem>) {
        val array = JSONArray()
        for (item in items) {
            array.put(
                JSONObject()
                    .put("id", item.id)
                    .put("title", item.title)
                    .put("body", item.body)
                    .put("when", item.whenMillis)
            )
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(KEY_ITEMS, array.toString())
            .apply()
    }
}

/** Shows the notification when a scheduled bill or recurring reminder fires. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 0)
        val title = intent.getStringExtra("title") ?: "Monee reminder"
        val body = intent.getStringExtra("body") ?: "A payment is due soon"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Bill reminders",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Unpaid bills and recurring payments due soon"
            }
            manager.createNotificationChannel(channel)
        }
        val open = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            id,
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_monee)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .build()
        try {
            NotificationManagerCompat.from(context).notify(id, notification)
        } catch (e: SecurityException) {
            // Notification permission revoked between check and notify.
        }
    }

    companion object {
        const val CHANNEL_ID = "bill_reminders"
    }
}

/** Restores scheduled reminders after a reboot, app update or clock change. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> ReminderScheduler.rescheduleStored(context)
        }
    }
}
