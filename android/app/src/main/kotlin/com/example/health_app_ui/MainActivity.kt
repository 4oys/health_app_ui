package com.example.health_app_ui

import android.app.UiModeManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private val healthScope = MainScope()

    override fun onDestroy() {
        healthScope.cancel()
        super.onDestroy()
    }

    private fun legacyCall(result: MethodChannel.Result, block: suspend () -> Unit) {
        healthScope.launch {
            try {
                block()
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                result.error("health_connect", error.message, null)
            }
        }
    }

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
                "healthStatus" -> when {
                    Build.VERSION.SDK_INT >= 34 -> result.success(HealthAccess.status(this))
                    Build.VERSION.SDK_INT >= 28 -> legacyCall(result) {
                        result.success(LegacyHealthAccess.status(this))
                    }
                    else -> result.success(emptyMap<String, Boolean>())
                }
                "openHealthConnectStore" -> {
                    val packageId = LegacyHealthAccess.PROVIDER
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$packageId"))
                            .setPackage("com.android.vending"))
                        result.success(null)
                    } catch (_: ActivityNotFoundException) {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW,
                                Uri.parse("https://play.google.com/store/apps/details?id=$packageId")))
                            result.success(null)
                        } catch (_: ActivityNotFoundException) {
                            result.error("unavailable", "No app can open Google Play", null)
                        }
                    }
                }
                "setHealthEnabled" -> changeHealth(call.argument<Boolean>("enabled") == true, result)
                "activitySourcesEnabled" -> result.success(ActivitySources.enabled(this))
                "setActivitySourcesEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") == true
                    ActivitySources.setEnabled(this, enabled)
                    if (enabled) result.success(null)
                    else PhoneSteps.change(this, false) { result.success(null) }
                }
                "samsungActivityConnected" -> legacyCall(result) {
                    result.success(SamsungActivityCalories.connected(this))
                }
                "samsungCaloriesAvailable" -> result.success(SamsungActivityCalories.available(this))
                "connectSamsungCalories" -> legacyCall(result) {
                    result.success(SamsungActivityCalories.request(this))
                }
                "readSamsungCalories" -> {
                    val start = call.argument<Number>("start")?.toLong()
                    val end = call.argument<Number>("end")?.toLong()
                    if (start == null || end == null || start >= end) {
                        result.error("invalid_range", "Invalid day", null)
                    } else {
                        legacyCall(result) {
                            result.success(if (ActivitySources.enabled(this)) SamsungActivityCalories.read(this, start, end) else null)
                        }
                    }
                }
                "phoneStepsStatus" -> result.success(PhoneSteps.status(this))
                "setPhoneStepsEnabled" -> changePhoneSteps(call.argument<Boolean>("enabled") == true, result)
                "readHealth" -> {
                    val start = call.argument<Number>("start")?.toLong()
                    val end = call.argument<Number>("end")?.toLong()
                    if (start == null || end == null || start >= end) {
                        result.error("invalid_range", "Invalid day", null)
                    } else {
                        readHealth(start, end, result)
                    }
                }
                "dailySummarySettings" -> legacyCall(result) { result.success(DailySummary.settings(this)) }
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
                "allowSummarySteps" -> allowSummarySteps(result)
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

    private fun changePhoneSteps(enabled: Boolean, result: MethodChannel.Result) {
        if (enabled && PhoneSteps.available(this) && !PhoneSteps.permitted(this)) {
            askPermissions(arrayOf(android.Manifest.permission.ACTIVITY_RECOGNITION), PHONE_STEPS_REQUEST, result)
            return
        }
        PhoneSteps.change(this, enabled) { error ->
            if (error == null) result.success(PhoneSteps.status(this))
            else result.error("phone_steps", error.message, null)
        }
    }

    private fun readHealth(start: Long, end: Long, result: MethodChannel.Result) {
        if (!ActivitySources.enabled(this)) {
            result.success(emptyMap<String, Any>())
            return
        }
        fun withPhoneSteps(health: Map<String, Any>) {
            val stepsFromHealthConnect = (health["steps"] as? Number)?.toInt()
            if ((stepsFromHealthConnect ?: 0) > 0 || !PhoneSteps.enabled(this)) {
                result.success(health)
            } else {
                PhoneSteps.read(this, start, minOf(end, System.currentTimeMillis())) { steps ->
                    result.success(if (steps == null) health else health + ("steps" to steps))
                }
            }
        }
        fun withSamsungSteps(health: Map<String, Any>) {
            legacyCall(result) {
                val steps = try {
                    SamsungActivityCalories.readSteps(this, start, end)
                } catch (error: CancellationException) {
                    throw error
                } catch (_: Exception) {
                    null
                }
                if (steps == null) withPhoneSteps(health)
                else result.success(health + ("steps" to steps))
            }
        }
        if (Build.VERSION.SDK_INT >= 34) {
            HealthAccess.read(this, start, end, object : MethodChannel.Result {
                @Suppress("UNCHECKED_CAST")
                override fun success(result: Any?) = withSamsungSteps(result as? Map<String, Any> ?: emptyMap())
                override fun error(code: String, message: String?, details: Any?) =
                    withSamsungSteps(mapOf("readFailed" to true))
                override fun notImplemented() = withSamsungSteps(emptyMap())
            })
        } else if (Build.VERSION.SDK_INT >= 28) {
            legacyCall(result) {
                val health = try {
                    LegacyHealthAccess.read(this, start, end)
                } catch (error: CancellationException) {
                    throw error
                } catch (_: Exception) {
                    mapOf("readFailed" to true)
                }
                withSamsungSteps(health)
            }
        } else {
            result.success(emptyMap<String, Any>())
        }
    }

    private fun changeHealth(enabled: Boolean, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 28) {
            result.success(emptyMap<String, Boolean>())
            return
        }
        if (Build.VERSION.SDK_INT < 34) {
            changeLegacyHealth(enabled, result)
            return
        }
        if (!enabled) {
            HealthAccess.setEnabled(this, false)
            result.success(HealthAccess.status(this))
            return
        }
        if (!HealthAccess.available(this)) {
            result.error("unavailable", "Health Connect is unavailable", null)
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

    private fun allowSummarySteps(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= 34) {
            if (HealthAccess.summaryStepsGranted(this)) result.success(true)
            else if (!HealthAccess.canRequestSummarySteps(this)) result.success(false)
            else askPermissions(arrayOf(HealthAccess.BACKGROUND), SUMMARY_STEPS_REQUEST, result)
        } else if (Build.VERSION.SDK_INT >= 28) {
            legacyCall(result) {
                val (canRequest, granted) = LegacyHealthAccess.summaryStepPermissions(this)
                if (granted || !canRequest) result.success(granted)
                else requestLegacyPermissions(setOf(HealthAccess.BACKGROUND), LEGACY_SUMMARY_REQUEST, result)
            }
        } else {
            result.success(false)
        }
    }

    private fun requestLegacyPermissions(
        requested: Set<String>, code: Int, result: MethodChannel.Result,
    ) {
        if (permissionResult != null) {
            result.error("permission_pending", "Another permission request is open", null)
            return
        }
        val intent = LegacyHealthAccess.permissionContract.createIntent(this, requested)
        permissionResult = result
        try {
            startActivityForResult(intent, code)
        } catch (error: ActivityNotFoundException) {
            permissionResult = null
            throw error
        }
    }

    private fun changeLegacyHealth(enabled: Boolean, result: MethodChannel.Result) {
        legacyCall(result) {
            if (!enabled) {
                HealthAccess.setEnabled(this, false)
            } else {
                val status = LegacyHealthAccess.status(this)
                if (status["available"] != true) {
                    result.success(status)
                    return@legacyCall
                }
                val requested = HealthAccess.permissions.toSet()
                if (!LegacyHealthAccess.grants(this).containsAll(requested)) {
                    requestLegacyPermissions(requested, LEGACY_HEALTH_REQUEST, result)
                    return@legacyCall
                }
                HealthAccess.setEnabled(this, true)
            }
            result.success(LegacyHealthAccess.status(this))
        }
    }

    @Deprecated("Handled for the Android 13 Health Connect provider")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (Build.VERSION.SDK_INT < 28 ||
            (requestCode != LEGACY_HEALTH_REQUEST && requestCode != LEGACY_SUMMARY_REQUEST)
        ) return
        val pending = permissionResult ?: return
        permissionResult = null
        legacyCall(pending) {
            if (requestCode == LEGACY_SUMMARY_REQUEST) {
                pending.success(LegacyHealthAccess.summaryStepPermissions(this).second)
                return@legacyCall
            }
            val granted = LegacyHealthAccess.grants(this)
            HealthAccess.setEnabled(this, granted.any { it in HealthAccess.permissions })
            pending.success(LegacyHealthAccess.status(this))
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
            PHONE_STEPS_REQUEST -> {
                permissionResult = null
                changePhoneSteps(PhoneSteps.permitted(this), pending)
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
        const val LEGACY_HEALTH_REQUEST = 44
        const val LEGACY_SUMMARY_REQUEST = 45
        const val PHONE_STEPS_REQUEST = 46
    }
}


internal object ActivitySources {
    private fun prefs(context: android.content.Context) =
        context.getSharedPreferences("anvia_device", android.content.Context.MODE_PRIVATE)

    fun enabled(context: android.content.Context): Boolean =
        prefs(context).getBoolean("activity_sources_enabled", true)

    fun setEnabled(context: android.content.Context, enabled: Boolean) {
        prefs(context).edit().putBoolean("activity_sources_enabled", enabled).apply()
    }
}
