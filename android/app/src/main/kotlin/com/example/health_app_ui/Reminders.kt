package com.example.health_app_ui

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import java.util.Calendar
import org.json.JSONArray

internal object Reminders {
    private const val CHANNEL = "anvia_reminders"
    private const val SCHEDULE = "reminders_schedule"
    private const val MAX_REMINDERS = 8

    private val defaults = listOf(
        mapOf("type" to "water", "hour" to 11, "minute" to 0, "days" to (1..7).toList()),
        mapOf("type" to "water", "hour" to 16, "minute" to 0, "days" to (1..7).toList()),
        mapOf("type" to "weight", "hour" to 8, "minute" to 0, "days" to (1..7).toList()),
    )

    fun schedule(context: Context): List<Map<String, Any>> {
        val saved = prefs(context).getString(SCHEDULE, null) ?: return defaults
        val entries = JSONArray(saved)
        return (0 until entries.length()).map { index ->
            val entry = entries.getJSONObject(index)
            val days = entry.getJSONArray("days")
            mapOf(
                "title" to if (entry.has("title")) entry.getString("title")
                    else if (entry.optString("type") == "water") "Пить воду" else "Записать вес",
                "hour" to entry.getInt("hour"),
                "minute" to entry.getInt("minute"),
                "days" to (0 until days.length()).map { days.getInt(it) },
            )
        }
    }

    fun saveSchedule(context: Context, entries: List<Map<String, Any>>?): Boolean {
        if (entries == null || entries.size > MAX_REMINDERS || entries.any {
            (it["title"] as? String)?.isNotBlank() != true ||
                (it["hour"] as? Int) !in 0..23 || (it["minute"] as? Int) !in 0..59 ||
                (it["days"] as? List<*>)?.let { days ->
                    days.isNotEmpty() && days.all { day -> (day as? Int) in 1..7 }
                } != true
        }) return false
        prefs(context).edit().putString(SCHEDULE, JSONArray(entries).toString()).apply()
        reschedule(context)
        return true
    }

    private fun prefs(context: Context) = context.getSharedPreferences("anvia_device", Context.MODE_PRIVATE)

    fun canNotify(context: Context): Boolean {
        val manager = context.getSystemService(NotificationManager::class.java)
        return (Build.VERSION.SDK_INT < 33 ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) &&
            manager.areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < 26 ||
                manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
    }

    fun enabled(context: Context): Boolean =
        prefs(context).getBoolean("reminders_enabled", false) && canNotify(context)

    fun setEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean("reminders_enabled", enabled).apply()
        if (enabled && Build.VERSION.SDK_INT >= 26) {
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, "Напоминания ANVIA", NotificationManager.IMPORTANCE_DEFAULT)
            )
        }
        reschedule(context)
    }

    fun reschedule(context: Context, onlyId: Int? = null) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val manager = context.getSystemService(NotificationManager::class.java)
        val enabled = enabled(context)
        if (onlyId == null || onlyId == DailySummary.ID) {
            val intent = alarmIntent(context, DailySummary.ID)
            val summary = DailySummary.time(context)
            if (enabled && summary != null) {
                val (hour, minute) = summary
                val next = Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, hour)
                    set(Calendar.MINUTE, minute)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                    if (timeInMillis <= System.currentTimeMillis()) {
                        add(Calendar.DAY_OF_YEAR, 1)
                        set(Calendar.HOUR_OF_DAY, hour)
                        set(Calendar.MINUTE, minute)
                    }
                }
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, intent)
            } else {
                alarms.cancel(intent)
                manager.cancel(DailySummary.ID)
            }
        }
        val reminders = schedule(context)
        for (id in 1..MAX_REMINDERS) {
            if (onlyId != null && id != onlyId) continue
            val intent = alarmIntent(context, id)
            val reminder = reminders.getOrNull(id - 1)
            if (!enabled || reminder == null) {
                alarms.cancel(intent)
                manager.cancel(id)
                continue
            }
            val now = System.currentTimeMillis()
            val days = reminder.getValue("days") as List<*>
            val whenToRun = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, reminder.getValue("hour") as Int)
                set(Calendar.MINUTE, reminder.getValue("minute") as Int)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                while (timeInMillis <= now || (get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1 !in days) {
                    add(Calendar.DAY_OF_YEAR, 1)
                    set(Calendar.HOUR_OF_DAY, reminder.getValue("hour") as Int)
                    set(Calendar.MINUTE, reminder.getValue("minute") as Int)
                }
            }
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenToRun.timeInMillis, intent)
        }
    }

    private fun alarmIntent(context: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        context, id, Intent(context, ReminderReceiver::class.java).putExtra("reminder", id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    fun deliver(context: Context, id: Int) {
        if (!enabled(context)) return
        val reminder = schedule(context).getOrNull(id - 1) ?: return
        val title = reminder["title"] as? String
            ?: if (reminder["type"] == "water") "Пить воду" else "Записать вес"
        notify(context, id, title)
    }

    fun notify(context: Context, id: Int, title: String, text: String? = null) {
        if (!enabled(context)) return
        val openApp = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
            else Notification.Builder(context)
        if (text != null) {
            builder.setContentText(text.replace("\n", " · "))
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setVisibility(Notification.VISIBILITY_PRIVATE)
        }
        val notification = builder.setContentTitle(title)
            .setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentIntent(openApp)
            .setAutoCancel(true)
            .build()
        try {
            context.getSystemService(NotificationManager::class.java).notify(id, notification)
        } catch (_: SecurityException) {
            // Notification permission may be revoked between checking and posting.
        }
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("reminder", 0)
        if (id == DailySummary.ID) {
            DailySummary.deliver(context, goAsync())
        } else if (id != 0) {
            Reminders.deliver(context, id)
        }
        Reminders.reschedule(context, id.takeIf { it != 0 })
    }
}
