package com.example.health_app_ui

import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import com.samsung.android.sdk.health.data.HealthDataService
import com.samsung.android.sdk.health.data.permission.AccessType
import com.samsung.android.sdk.health.data.permission.Permission
import com.samsung.android.sdk.health.data.request.DataType
import com.samsung.android.sdk.health.data.request.DataTypes
import com.samsung.android.sdk.health.data.request.LocalTimeFilter
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId
import kotlin.math.roundToInt
import kotlinx.coroutines.withTimeoutOrNull

internal object SamsungActivityCalories {
    fun available(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < 29) return false
        return try {
            context.packageManager.getApplicationInfo("com.sec.android.app.shealth", 0).enabled
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }

    private val permissions by lazy {
        setOf(Permission.of(DataTypes.ACTIVITY_SUMMARY, AccessType.READ), Permission.of(DataTypes.STEPS, AccessType.READ))
    }

    suspend fun connected(context: Context): Boolean =
        available(context) && HealthDataService.getStore(context.applicationContext)
            .getGrantedPermissions(permissions).contains(Permission.of(DataTypes.ACTIVITY_SUMMARY, AccessType.READ))

    suspend fun request(activity: Activity): Boolean {
        if (!available(activity)) return false
        val store = HealthDataService.getStore(activity.applicationContext)
        if (store.getGrantedPermissions(permissions).containsAll(permissions)) return true
        return store.requestPermissions(permissions, activity).containsAll(permissions)
    }

    suspend fun readSteps(context: Context, start: Long, end: Long): Int? =
        withTimeoutOrNull(4000) {
            if (!available(context)) return@withTimeoutOrNull null
            val store = HealthDataService.getStore(context.applicationContext)
            val permission = setOf(Permission.of(DataTypes.STEPS, AccessType.READ))
            if (!store.getGrantedPermissions(permission).containsAll(permission)) return@withTimeoutOrNull null
            val zone = ZoneId.systemDefault()
            val from = LocalDateTime.ofInstant(Instant.ofEpochMilli(start), zone)
            val until = LocalDateTime.ofInstant(Instant.ofEpochMilli(minOf(end, System.currentTimeMillis())), zone)
            if (!until.isAfter(from)) return@withTimeoutOrNull null
            val request = DataType.StepsType.TOTAL.requestBuilder
                .setLocalTimeFilter(LocalTimeFilter.of(from, until)).build()
            store.aggregateData(request).dataList.firstOrNull()?.value?.toInt()
        }

    suspend fun read(context: Context, start: Long, end: Long): Int? =
        withTimeoutOrNull(4000) {
            if (!connected(context)) return@withTimeoutOrNull null
            val zone = ZoneId.systemDefault()
            val from = LocalDateTime.ofInstant(Instant.ofEpochMilli(start), zone)
            val until = LocalDateTime.ofInstant(
                Instant.ofEpochMilli(minOf(end, System.currentTimeMillis())), zone,
            )
            if (!until.isAfter(from)) return@withTimeoutOrNull null
            val request = DataType.ActivitySummaryType.TOTAL_ACTIVE_CALORIES_BURNED
                .requestBuilder.setLocalTimeFilter(LocalTimeFilter.of(from, until)).build()
            HealthDataService.getStore(context.applicationContext)
                .aggregateData(request).dataList.firstOrNull()?.value
                ?.takeIf { it.isFinite() && it >= 0 }?.roundToInt()
        }
}
