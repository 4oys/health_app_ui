package com.example.health_app_ui

import android.content.BroadcastReceiver
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteException
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import java.util.Calendar
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

internal object DailySummary {
    const val ID = 9

    private fun prefs(context: Context) =
        context.getSharedPreferences("anvia_device", Context.MODE_PRIVATE)

    suspend fun settings(context: Context): Map<String, Any> {
        val (canRequest, granted) = when {
            !ActivitySources.enabled(context) -> false to false
            Build.VERSION.SDK_INT >= 34 ->
                HealthAccess.canRequestSummarySteps(context) to HealthAccess.summaryStepsGranted(context)
            Build.VERSION.SDK_INT >= 28 -> LegacyHealthAccess.summaryStepPermissions(context)
            else -> false to false
        }
        return mapOf(
            "enabled" to prefs(context).getBoolean("daily_summary_enabled", false),
            "hour" to prefs(context).getInt("daily_summary_hour", 21),
            "minute" to prefs(context).getInt("daily_summary_minute", 0),
            "canRequestSteps" to canRequest,
            "stepsGranted" to granted,
            "phoneStepsEnabled" to (ActivitySources.enabled(context) && PhoneSteps.enabled(context)),
        )
    }

    fun time(context: Context): Pair<Int, Int>? {
        val preferences = prefs(context)
        if (!preferences.getBoolean("daily_summary_enabled", false)) return null
        return preferences.getInt("daily_summary_hour", 21) to
            preferences.getInt("daily_summary_minute", 0)
    }

    fun save(context: Context, enabled: Boolean, hour: Int, minute: Int) {
        prefs(context).edit()
            .putBoolean("daily_summary_enabled", enabled)
            .putInt("daily_summary_hour", hour)
            .putInt("daily_summary_minute", minute)
            .apply()
        Reminders.reschedule(context, ID)
    }

    fun deliver(context: Context, pending: BroadcastReceiver.PendingResult) {
        if (!Reminders.enabled(context) || time(context) == null) {
            pending.finish()
            return
        }
        val now = Calendar.getInstance()
        val totals = loadTotals(context, now)
        if (totals == null) {
            pending.finish()
            return
        }

        val start = (now.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        // A provider can publish the current count as a record covering the entire day.
        val nextMidnight = (start.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, 1) }
        val activityEnabled = ActivitySources.enabled(context)
        val scope = CoroutineScope(Dispatchers.Main)
        val activityCalories = scope.async {
            if (!activityEnabled) return@async 0
            try {
                SamsungActivityCalories.read(context, start.timeInMillis, nextMidnight.timeInMillis) ?: 0
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                Log.w("AnviaDailySummary", "Could not read Samsung activity calories", error)
                0
            }
        }

        val samsungSteps = scope.async {
            if (!activityEnabled) return@async null
            try {
                SamsungActivityCalories.readSteps(context, start.timeInMillis, nextMidnight.timeInMillis)
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                Log.w("AnviaDailySummary", "Could not read Samsung steps", error)
                null
            }
        }

        val handler = Handler(Looper.getMainLooper())
        var finished = false
        fun complete(steps: Int?) {
            if (finished) return
            finished = true
            handler.removeCallbacksAndMessages(null)
            scope.launch {
                try {
                    val calories = activityCalories.await()
                    if (time(context) != null) {
                        val target = totals.calorieTarget + calories
                        val excess = totals.eatenCalories - target
                        val calorieLine = if (target > 0 && excess > 0) {
                            "Калории: сверх нормы $excess ккал"
                        } else {
                            goalLine("Калории", totals.eatenCalories, target, "ккал")
                        }
                        val stepLine = (samsungSteps.await() ?: steps)?.let { goalLine("Шаги", it, 10_000, "шагов") }
                        val lines = listOfNotNull(calorieLine, totals.waterLine, stepLine)
                        Reminders.notify(context, ID, "Итоги дня", lines.joinToString("\n"))
                    }
                } finally {
                    pending.finish()
                }
            }
        }

        if (!activityEnabled) {
            complete(null)
            return
        }

        var sourceResolved = false
        fun resolveSteps(steps: Int?) {
            if (sourceResolved) return
            sourceResolved = true
            handler.removeCallbacksAndMessages(null)
            if ((steps != null && steps > 0) || !PhoneSteps.enabled(context)) {
                complete(steps)
                return
            }
            handler.postDelayed({ complete(steps) }, 4000)
            try {
                PhoneSteps.read(context, start.timeInMillis, now.timeInMillis) { localSteps ->
                    complete(localSteps ?: steps)
                }
            } catch (_: RuntimeException) {
                complete(steps)
            }
        }
        if (Build.VERSION.SDK_INT in 28..33) {
            scope.launch {
                var steps: Int? = null
                try {
                    steps = withTimeoutOrNull(4000) {
                        LegacyHealthAccess.readSummarySteps(
                            context, Instant.ofEpochMilli(start.timeInMillis),
                            Instant.ofEpochMilli(nextMidnight.timeInMillis),
                        )
                    }
                } catch (error: CancellationException) {
                    throw error
                } catch (error: Exception) {
                    Log.w("AnviaDailySummary", "Could not read steps in the background", error)
                } finally {
                    resolveSteps(steps)
                }
            }
            return
        }
        if (Build.VERSION.SDK_INT < 34 || !HealthAccess.summaryStepsGranted(context)) {
            resolveSteps(null)
            return
        }
        handler.postDelayed({ resolveSteps(null) }, 4000)
        try {
            HealthAccess.read(context, start.timeInMillis, nextMidnight.timeInMillis, object : MethodChannel.Result {
                override fun success(result: Any?) =
                    resolveSteps(((result as? Map<*, *>)?.get("steps") as? Number)?.toInt())
                override fun error(code: String, message: String?, details: Any?) = resolveSteps(null)
                override fun notImplemented() = resolveSteps(null)
            }, stepsOnly = true)
        } catch (_: RuntimeException) {
            resolveSteps(null)
        }
    }

    private data class Totals(val calorieTarget: Int, val eatenCalories: Int, val waterLine: String)

    private fun loadTotals(context: Context, day: Calendar): Totals? {
        val dbFile = context.getDatabasePath("anvia_local.db")
        if (!dbFile.isFile) return null
        val date = "%04d-%02d-%02d".format(
            java.util.Locale.ROOT,
            day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH),
        )
        return try {
            SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
                val calorieTarget = if (db.version >= 8) "COALESCE(manual_calories, calories)" else "calories"
                db.rawQuery(
                    """
                    SELECT $calorieTarget,
                      COALESCE((SELECT ROUND(SUM(kcal * grams / 100.0)) FROM food_entries WHERE day = ?), 0),
                      COALESCE((SELECT goal_ml FROM water_settings WHERE id = 1), 2000),
                      COALESCE((SELECT volume FROM water WHERE day = ?), 0)
                    FROM profile WHERE id = 1 AND active = 1
                    """.trimIndent(),
                    arrayOf(date, date),
                ).use { cursor ->
                    if (!cursor.moveToFirst()) null else Totals(
                        calorieTarget = cursor.getInt(0),
                        eatenCalories = cursor.getInt(1),
                        waterLine = goalLine("Вода", cursor.getInt(3), cursor.getInt(2), "мл"),
                    )
                }
            }
        } catch (error: SQLiteException) {
            Log.w("AnviaDailySummary", "Could not read daily goals", error)
            null
        }
    }

    private fun goalLine(label: String, value: Int, goal: Int, unit: String): String =
        when {
            goal <= 0 -> "$label: цель не задана"
            value >= goal -> "$label: цель выполнена"
            else -> "$label: осталось ${goal - value} $unit"
        }
}
