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

internal object Reminders {
    private const val CHANNEL = "anvia_reminders"
    private data class Reminder(val id: Int, val hour: Int, val title: String, val text: String)
    private val reminders = listOf(
        Reminder(1, 11, "Вода за день", "Если уже пили воду, запишите объём в ANVIA."),
        Reminder(2, 16, "Вода за день", "Загляните в трекер воды и обновите записи."),
        Reminder(3, 8, "Запись веса", "Если сегодня взвешивались, сохраните результат в ANVIA."),
    )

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
        for (reminder in reminders) {
            if (onlyId != null && reminder.id != onlyId) continue
            val intent = alarmIntent(context, reminder.id)
            if (enabled) {
                val whenToRun = Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, reminder.hour)
                    set(Calendar.MINUTE, 0)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                    if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
                }
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenToRun.timeInMillis, intent)
            } else {
                alarms.cancel(intent)
                manager.cancel(reminder.id)
            }
        }
    }

    private fun alarmIntent(context: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        context, id, Intent(context, ReminderReceiver::class.java).putExtra("reminder", id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    fun deliver(context: Context, id: Int) {
        if (!enabled(context)) return
        val reminder = reminders.firstOrNull { it.id == id } ?: return
        val openApp = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
            else Notification.Builder(context)
        val notification = builder.setContentTitle(reminder.title)
            .setContentText(reminder.text)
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
        if (id != 0) Reminders.deliver(context, id)
        Reminders.reschedule(context, id.takeIf { it != 0 })
    }
}
