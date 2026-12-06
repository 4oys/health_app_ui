package com.example.health_app_ui

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.fitness.FitnessLocal
import com.google.android.gms.fitness.LocalRecordingClient
import com.google.android.gms.fitness.data.LocalDataType
import com.google.android.gms.fitness.data.LocalField
import com.google.android.gms.fitness.request.LocalDataReadRequest
import java.util.concurrent.TimeUnit

internal object PhoneSteps {
    private const val ENABLED = "phone_steps_enabled"

    private fun prefs(context: Context) =
        context.getSharedPreferences("anvia_device", Context.MODE_PRIVATE)

    fun available(context: Context): Boolean =
        Build.VERSION.SDK_INT >= 29 &&
            GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(
                context, LocalRecordingClient.LOCAL_RECORDING_CLIENT_MIN_VERSION_CODE
            ) == ConnectionResult.SUCCESS

    fun permitted(context: Context): Boolean =
        context.checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) ==
            PackageManager.PERMISSION_GRANTED

    fun enabled(context: Context): Boolean =
        prefs(context).getBoolean(ENABLED, false) && permitted(context) && available(context)

    fun status(context: Context): Map<String, Boolean> =
        mapOf("available" to available(context), "enabled" to enabled(context))

    fun change(context: Context, enabled: Boolean, done: (Exception?) -> Unit) {
        if (enabled && (!available(context) || !permitted(context))) {
            done(null)
            return
        }
        if (!enabled && !prefs(context).getBoolean(ENABLED, false)) {
            done(null)
            return
        }
        val client = FitnessLocal.getLocalRecordingClient(context)
        val steps = LocalDataType.TYPE_STEP_COUNT_DELTA
        val operation = if (enabled) client.subscribe(steps) else client.unsubscribe(steps)
        operation.addOnSuccessListener {
            prefs(context).edit().putBoolean(ENABLED, enabled).apply()
            done(null)
        }.addOnFailureListener { done(it) }
    }

    fun read(context: Context, start: Long, end: Long, done: (Int?) -> Unit) {
        if (!enabled(context) || end <= start) {
            done(null)
            return
        }
        val request = LocalDataReadRequest.Builder()
            .aggregate(LocalDataType.TYPE_STEP_COUNT_DELTA)
            .bucketByTime(1, TimeUnit.DAYS)
            .setTimeRange(start, end, TimeUnit.MILLISECONDS)
            .build()
        FitnessLocal.getLocalRecordingClient(context).readData(request)
            .addOnSuccessListener { response ->
                val points = response.buckets.flatMap { it.dataSets }.flatMap { it.dataPoints }
                done(points.takeIf { it.isNotEmpty() }?.sumOf { it.getValue(LocalField.FIELD_STEPS).asInt() })
            }
            .addOnFailureListener { done(null) }
            .addOnCanceledListener { done(null) }
    }
}
