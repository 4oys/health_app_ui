package com.example.health_app_ui

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.Duration
import java.time.Instant
import kotlinx.coroutines.CancellationException
import kotlin.math.roundToInt

internal object LegacyHealthAccess {
    const val PROVIDER = "com.google.android.apps.healthdata"
    val permissionContract = PermissionController.createRequestPermissionResultContract(PROVIDER)

    private fun availability(context: Context) = HealthConnectClient.getSdkStatus(context, PROVIDER)
    private fun client(context: Context) = HealthConnectClient.getOrCreate(context, PROVIDER)

    suspend fun grants(context: Context): Set<String> =
        if (availability(context) == HealthConnectClient.SDK_AVAILABLE)
            client(context).permissionController.getGrantedPermissions()
        else emptySet()

    suspend fun status(context: Context): Map<String, Boolean> {
        val availability = availability(context)
        val available = availability == HealthConnectClient.SDK_AVAILABLE
        val enabled = available && HealthAccess.isEnabled(context)
        val count = if (enabled) grants(context).count { it in HealthAccess.permissions } else 0
        return mapOf(
            "available" to available,
            "installRequired" to (availability == HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED),
            "enabled" to enabled,
            "connected" to (count > 0),
            "partial" to (count in 1 until HealthAccess.permissions.size),
        )
    }

    suspend fun read(context: Context, startMillis: Long, endMillis: Long): Map<String, Any> {
        if (!HealthAccess.isEnabled(context)) return emptyMap()
        val grants = grants(context)
        if (grants.isEmpty()) return emptyMap()
        val client = client(context)
        val start = Instant.ofEpochMilli(startMillis)
        val end = Instant.ofEpochMilli(endMillis)
        val day = TimeRangeFilter.between(start, end)
        val values = mutableMapOf<String, Any>()
        suspend fun readGranted(permission: String, read: suspend () -> Unit) {
            if (permission !in grants) return
            try {
                read()
            } catch (error: CancellationException) {
                throw error
            } catch (_: Exception) {
                values["readFailed"] = true
            }
        }

        readGranted("android.permission.health.READ_STEPS") {
            val result = client.aggregate(AggregateRequest(setOf(StepsRecord.COUNT_TOTAL), day))
            result[StepsRecord.COUNT_TOTAL]?.let { values["steps"] = it }
        }
        readGranted("android.permission.health.READ_ACTIVE_CALORIES_BURNED") {
            val metric = ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL
            val result = client.aggregate(AggregateRequest(setOf(metric), day))
            result[metric]?.let { values["burnedCalories"] = it.inKilocalories.roundToInt() }
        }
        readGranted("android.permission.health.READ_HEART_RATE") {
            val result = client.readRecords(ReadRecordsRequest(HeartRateRecord::class, day, ascendingOrder = false, pageSize = 50))
            result.records.asSequence().flatMap { it.samples.asSequence() }
                .filter { it.time >= start && it.time < end }.maxByOrNull { it.time }
                ?.let { values["heartRate"] = it.beatsPerMinute }
        }
        readGranted("android.permission.health.READ_SLEEP") {
            val overnight = TimeRangeFilter.between(start.minus(Duration.ofHours(24)), end)
            val result = client.readRecords(ReadRecordsRequest(SleepSessionRecord::class, overnight, ascendingOrder = false, pageSize = 50))
            val session = result.records.filter {
                it.endTime >= start && it.endTime < end && it.stages.isNotEmpty()
            }.maxByOrNull { it.endTime }
            val phases = mapOf(
                SleepSessionRecord.STAGE_TYPE_DEEP to "Глубокий",
                SleepSessionRecord.STAGE_TYPE_LIGHT to "Лёгкий",
                SleepSessionRecord.STAGE_TYPE_REM to "Быстрый",
            )
            val minutes = session?.stages.orEmpty().filter { it.stage in phases }.groupBy { it.stage }
                .mapKeys { phases.getValue(it.key) }
                .mapValues { (_, stages) ->
                    stages.sumOf { Duration.between(it.startTime, it.endTime).seconds } / 60
                }
            if (minutes.isNotEmpty()) values["sleep"] = minutes
        }
        return values
    }
}
