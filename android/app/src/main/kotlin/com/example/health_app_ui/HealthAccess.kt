package com.example.health_app_ui

import android.annotation.TargetApi
import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.content.pm.PackageManager
import android.health.connect.AggregateRecordsRequest
import android.health.connect.AggregateRecordsResponse
import android.health.connect.HealthConnectException
import android.health.connect.HealthConnectManager
import android.health.connect.ReadRecordsRequestUsingFilters
import android.health.connect.ReadRecordsResponse
import android.health.connect.TimeInstantRangeFilter
import android.health.connect.datatypes.ActiveCaloriesBurnedRecord
import android.health.connect.datatypes.HeartRateRecord
import android.health.connect.datatypes.IntervalRecord
import android.health.connect.datatypes.SleepSessionRecord
import android.health.connect.datatypes.StepsRecord
import android.health.connect.datatypes.TotalCaloriesBurnedRecord
import android.health.connect.datatypes.units.Energy
import android.os.Build
import android.os.Bundle
import android.os.OutcomeReceiver
import io.flutter.plugin.common.MethodChannel
import java.time.Duration
import java.time.Instant
import kotlin.math.roundToInt

internal object HealthAccess {
    const val BACKGROUND = "android.permission.health.READ_HEALTH_DATA_IN_BACKGROUND"

    fun canRequestSummarySteps(context: Context): Boolean =
        available(context) && preferences(context).getBoolean("health_enabled", false) &&
            granted(context, STEPS)

    fun summaryStepsGranted(context: Context): Boolean =
        canRequestSummarySteps(context) && granted(context, BACKGROUND)

    const val STEPS = "android.permission.health.READ_STEPS"
    private const val HEART = "android.permission.health.READ_HEART_RATE"
    private const val SLEEP = "android.permission.health.READ_SLEEP"
    private const val ENERGY = "android.permission.health.READ_ACTIVE_CALORIES_BURNED"
    const val TOTAL_ENERGY = "android.permission.health.READ_TOTAL_CALORIES_BURNED"
    val permissions = listOf(STEPS, HEART, SLEEP, ENERGY, TOTAL_ENERGY)

    fun available(context: Context): Boolean =
        Build.VERSION.SDK_INT >= 34 && context.getSystemService(HealthConnectManager::class.java) != null

    private fun granted(context: Context, permission: String): Boolean =
        context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun preferences(context: Context) = context.getSharedPreferences("anvia_device", Context.MODE_PRIVATE)

    fun isEnabled(context: Context): Boolean =
        preferences(context).getBoolean("health_enabled", false)

    fun setEnabled(context: Context, value: Boolean) {
        preferences(context).edit().putBoolean("health_enabled", value).apply()
    }

    fun status(context: Context): Map<String, Boolean> {
        val supported = available(context)
        val enabled = supported && preferences(context).getBoolean("health_enabled", false)
        val grants = if (enabled) permissions.count { granted(context, it) } else 0
        return mapOf(
            "available" to supported,
            "enabled" to enabled,
            "connected" to (grants > 0),
            "partial" to (grants in 1 until permissions.size),
        )
    }

    @TargetApi(34)
    fun read(
        context: Context, startMillis: Long, endMillis: Long, result: MethodChannel.Result,
        stepsOnly: Boolean = false,
    ) {
        val client = context.getSystemService(HealthConnectManager::class.java)
        if (client == null || status(context)["connected"] != true) {
            result.success(emptyMap<String, Any>())
            return
        }
        val allowed = (if (stepsOnly) listOf(STEPS) else permissions).filter { granted(context, it) }
        if (allowed.isEmpty()) {
            result.success(emptyMap<String, Any>())
            return
        }
        val start = Instant.ofEpochMilli(startMillis)
        val end = Instant.ofEpochMilli(endMillis)
        val day = TimeInstantRangeFilter.Builder().setStartTime(start).setEndTime(end).build()
        val values = mutableMapOf<String, Any>()
        var remaining = allowed.size
        fun complete() {
            if (--remaining == 0) result.success(values)
        }

        // All callbacks use the main executor so partial responses share one result.
        fun <T> callback(consume: (T) -> Unit): OutcomeReceiver<T, HealthConnectException> =
            object : OutcomeReceiver<T, HealthConnectException> {
                override fun onResult(response: T) {
                    try {
                        consume(response)
                    } catch (_: RuntimeException) {
                        values["readFailed"] = true
                    } finally {
                        complete()
                    }
                }

                override fun onError(error: HealthConnectException) {
                    values["readFailed"] = true
                    complete()
                }
            }

        fun readGranted(permission: String, request: () -> Unit) {
            if (permission !in allowed) return
            try {
                request()
            } catch (_: RuntimeException) {
                values["readFailed"] = true
                complete()
            }
        }

        // A newly connected source can have readable records before it is included in
        // Health Connect's aggregate. Use a single source in that case to avoid adding
        // the same activity from a phone and a watch.
        fun <T : IntervalRecord> readSourceTotal(
            type: Class<T>, key: String, amount: (T) -> Double,
        ) {
            val totals = mutableMapOf<String, Double>()
            fun readPage(token: Long?) {
                val builder = ReadRecordsRequestUsingFilters.Builder(type)
                    .setTimeRangeFilter(day).setPageSize(500)
                if (token != null) builder.setPageToken(token)
                remaining++
                try {
                    client.readRecords(builder.build(), context.mainExecutor, callback<ReadRecordsResponse<T>> { response ->
                        for (record in response.records) {
                            val overlapStart = maxOf(start, record.startTime)
                            val overlapEnd = minOf(end, record.endTime)
                            val duration = Duration.between(record.startTime, record.endTime).toMillis()
                            if (duration > 0 && overlapEnd > overlapStart) {
                                val fraction = Duration.between(overlapStart, overlapEnd).toMillis().toDouble() / duration
                                val source = record.metadata.dataOrigin.packageName
                                totals[source] = (totals[source] ?: 0.0) + amount(record) * fraction
                            }
                        }
                        if (response.nextPageToken != -1L) {
                            readPage(response.nextPageToken)
                        } else {
                            totals.values.maxOrNull()?.let { values[key] = it.roundToInt() }
                        }
                    })
                } catch (_: RuntimeException) {
                    values["readFailed"] = true
                    complete()
                }
            }
            readPage(null)
        }

        readGranted(STEPS) {
            val request = AggregateRecordsRequest.Builder<Long>(day)
                .addAggregationType(StepsRecord.STEPS_COUNT_TOTAL).build()
            client.aggregate(request, context.mainExecutor, callback<AggregateRecordsResponse<Long>> {
                val count = it.get(StepsRecord.STEPS_COUNT_TOTAL)
                if (count != null) values["steps"] = count
                else readSourceTotal(StepsRecord::class.java, "steps") { record -> record.count.toDouble() }
            })
        }
        readGranted(ENERGY) {
            val request = AggregateRecordsRequest.Builder<Energy>(day)
                .addAggregationType(ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL).build()
            client.aggregate(request, context.mainExecutor, callback<AggregateRecordsResponse<Energy>> {
                val energy = it.get(ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL)
                if (energy != null) {
                    values["burnedCalories"] = (energy.inCalories / 1000).roundToInt()
                } else {
                    readSourceTotal(ActiveCaloriesBurnedRecord::class.java, "burnedCalories") { record ->
                        record.energy.inCalories / 1000
                    }
                }
            })
        }
        readGranted(TOTAL_ENERGY) {
            val metric = TotalCaloriesBurnedRecord.ENERGY_TOTAL
            val request = AggregateRecordsRequest.Builder<Energy>(day).addAggregationType(metric).build()
            client.aggregate(request, context.mainExecutor, callback<AggregateRecordsResponse<Energy>> {
                val energy = it.get(metric)
                if (energy != null) {
                    values["totalBurnedCalories"] = (energy.inCalories / 1000).roundToInt()
                } else {
                    readSourceTotal(TotalCaloriesBurnedRecord::class.java, "totalBurnedCalories") { record ->
                        record.energy.inCalories / 1000
                    }
                }
            })
        }
        readGranted(HEART) {
            val request = ReadRecordsRequestUsingFilters.Builder(HeartRateRecord::class.java)
                .setTimeRangeFilter(day).setAscending(false).setPageSize(50).build()
            client.readRecords(request, context.mainExecutor, callback<ReadRecordsResponse<HeartRateRecord>> {
                it.records.asSequence().flatMap { record -> record.samples.asSequence() }
                    .filter { sample -> sample.time >= start && sample.time < end }
                    .maxByOrNull { sample -> sample.time }
                    ?.let { sample -> values["heartRate"] = sample.beatsPerMinute }
            })
        }
        readGranted(SLEEP) {
            val overnight = TimeInstantRangeFilter.Builder()
                .setStartTime(start.minus(Duration.ofHours(24))).setEndTime(end).build()
            val request = ReadRecordsRequestUsingFilters.Builder(SleepSessionRecord::class.java)
                .setTimeRangeFilter(overnight).setAscending(false).setPageSize(50).build()
            client.readRecords(request, context.mainExecutor, callback<ReadRecordsResponse<SleepSessionRecord>> {
                val session = it.records.filter { record ->
                    record.endTime >= start && record.endTime < end && record.stages.isNotEmpty()
                }.maxByOrNull { record -> record.endTime }
                val minutes = session?.stages?.groupBy { stage -> stage.type }?.mapValues { (_, stages) ->
                    stages.sumOf { stage -> Duration.between(stage.startTime, stage.endTime).seconds }.div(60)
                }.orEmpty()
                val phases = mapOf(
                    "Глубокий" to SleepSessionRecord.StageType.STAGE_TYPE_SLEEPING_DEEP,
                    "Лёгкий" to SleepSessionRecord.StageType.STAGE_TYPE_SLEEPING_LIGHT,
                    "Быстрый" to SleepSessionRecord.StageType.STAGE_TYPE_SLEEPING_REM,
                ).mapNotNull { (label, type) -> minutes[type]?.let { label to it } }.toMap()
                if (phases.isNotEmpty()) values["sleep"] = phases
            })
        }
    }
}

class HealthPermissionsActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AlertDialog.Builder(this)
            .setTitle("Доступ к данным здоровья")
            .setMessage(
                "ANVIA считывает разрешённые шаги, пульс, фазы сна и расход калорий из Health Connect " +
                    "для отображения в приложении. ANVIA не записывает данные в Health Connect " +
                    "и не отправляет эти показатели на сервер. С отдельного разрешения ANVIA читает шаги в фоне для «Итогов дня». Доступ можно отозвать в настройках Health Connect."
            )
            .setPositiveButton("Закрыть") { _, _ -> finish() }
            .setOnCancelListener { finish() }
            .show()
    }
}
