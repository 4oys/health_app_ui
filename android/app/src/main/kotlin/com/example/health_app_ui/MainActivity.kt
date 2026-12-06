package com.example.health_app_ui

import android.app.UiModeManager
import android.os.Build
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (Reminders.enabled(this)) Reminders.reschedule(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "anvia/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "setLaunchDarkMode" -> {
                    val dark = call.argument<Boolean>("dark")
                    if (dark != null && Build.VERSION.SDK_INT >= 31) {
                        val mode = if (dark) UiModeManager.MODE_NIGHT_YES else UiModeManager.MODE_NIGHT_NO
                        getSystemService(UiModeManager::class.java).setApplicationNightMode(mode)
                    }
                    result.success(null)
                }
                "healthStatus" -> result.success(HealthAccess.status(this))
                "setHealthEnabled" -> changeHealth(call.argument<Boolean>("enabled") == true, result)
                "readHealth" -> {
                    val start = call.argument<Number>("start")?.toLong()
                    val end = call.argument<Number>("end")?.toLong()
                    if (start == null || end == null || start >= end) {
                        result.error("invalid_range", "Invalid day", null)
                    } else if (Build.VERSION.SDK_INT >= 34) {
                        HealthAccess.read(this, start, end, result)
                    } else {
                        result.success(emptyMap<String, Any>())
                    }
                }
                "dailySummarySettings" -> result.success(DailySummary.settings(this))
                "saveDailySummarySettings" -> {
                    val enabled = call.argument<Boolean>("enabled") == true
                    val hour = call.argument<Int>("hour")
                    val minute = call.argument<Int>("minute")
                    if (hour == null || hour !in 0..23 || minute == null || minute !in 0..59) {
                        result.error("invalid_time", "Invalid summary time", null)
                    } else {
                        DailySummary.save(this, enabled, hour, minute)
                        result.success(null)
                    }
                }
                "allowSummarySteps" -> {
                    if (HealthAccess.summaryStepsGranted(this)) result.success(true)
                    else if (!HealthAccess.canRequestSummarySteps(this)) result.success(false)
                    else askPermissions(
                        arrayOf(HealthAccess.BACKGROUND), SUMMARY_STEPS_REQUEST, result
                    )
                }
                "reminderSchedule" -> result.success(Reminders.schedule(this))
                "saveReminderSchedule" -> {
                    if (Reminders.saveSchedule(this, call.argument("entries"))) result.success(null)
                    else result.error("invalid_schedule", "Invalid reminder schedule", null)
                }
                "remindersEnabled" -> result.success(Reminders.enabled(this))
                "setRemindersEnabled" -> changeReminders(call.argument<Boolean>("enabled") == true, result)
                else -> result.notImplemented()
            }
        }
    }

    private fun changeHealth(enabled: Boolean, result: MethodChannel.Result) {
        if (!enabled) {
            HealthAccess.setEnabled(this, false)
            result.success(HealthAccess.status(this))
            return
        }
        if (!HealthAccess.available(this)) {
            result.error("unavailable", "Health Connect requires Android 14 or newer", null)
            return
        }
        val missing = HealthAccess.permissions.filter { checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }
        if (missing.isEmpty()) {
            HealthAccess.setEnabled(this, true)
            result.success(HealthAccess.status(this))
        } else {
            askPermissions(missing.toTypedArray(), HEALTH_REQUEST, result)
        }
    }

    private fun changeReminders(enabled: Boolean, result: MethodChannel.Result) {
        if (enabled && Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            askPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), REMINDER_REQUEST, result)
            return
        }
        Reminders.setEnabled(this, enabled && Reminders.canNotify(this))
        result.success(Reminders.enabled(this))
    }

    private fun askPermissions(permissions: Array<String>, code: Int, result: MethodChannel.Result) {
        if (permissionResult != null) {
            result.error("permission_pending", "Another permission request is open", null)
            return
        }
        permissionResult = result
        requestPermissions(permissions, code)
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        val pending = permissionResult ?: return
        when (code) {
            HEALTH_REQUEST -> {
                permissionResult = null
                HealthAccess.setEnabled(this, HealthAccess.permissions.any {
                    checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
                })
                pending.success(HealthAccess.status(this))
            }
            SUMMARY_STEPS_REQUEST -> {
                permissionResult = null
                pending.success(HealthAccess.summaryStepsGranted(this))
            }
            REMINDER_REQUEST -> {
                permissionResult = null
                Reminders.setEnabled(this, Reminders.canNotify(this))
                pending.success(Reminders.enabled(this))
            }
        }
    }

    private companion object {
        const val HEALTH_REQUEST = 41
        const val REMINDER_REQUEST = 42
        const val SUMMARY_STEPS_REQUEST = 43
    }
}
