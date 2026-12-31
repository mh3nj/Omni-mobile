package com.example.omni

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.changes.DeletionChange
import androidx.health.connect.client.changes.UpsertionChange
import androidx.health.connect.client.records.BloodGlucoseRecord
import androidx.health.connect.client.records.HydrationRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.request.ChangesTokenRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import java.time.temporal.ChronoUnit
import kotlin.coroutines.Continuation
import kotlin.coroutines.EmptyCoroutineContext
import kotlin.coroutines.startCoroutine
import kotlin.reflect.KClass

/**
 * Health Connect bridge for Omni. Exposes SDK status, permission requests,
 * a 30 day backfill read and incremental ChangesToken reads. Record
 * deduplication and HLC conflict handling happen in Dart.
 */
class HealthConnectBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "omni/health_connect")
    private val appContext: Context = activity.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private var pendingPermissionResult: MethodChannel.Result? = null
    private val permissionContract = PermissionController.createRequestPermissionResultContract()

    init {
        channel.setMethodCallHandler(this)
    }

    /** Handles the permission contract result from the host activity. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val pending = pendingPermissionResult ?: return true
        pendingPermissionResult = null
        val granted = try {
            permissionContract.parseResult(resultCode, data)
        } catch (_: Exception) {
            emptySet<String>()
        }
        pending.success(granted.toList())
        return true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> {
                val status = when (HealthConnectClient.getSdkStatus(appContext)) {
                    HealthConnectClient.SDK_AVAILABLE -> "available"
                    HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "update_required"
                    else -> "unavailable"
                }
                result.success(mapOf("status" to status))
            }
            "granted" -> runSuspend(result) {
                val client = HealthConnectClient.getOrCreate(appContext)
                client.permissionController.getGrantedPermissions().filter { it in PERMISSIONS }
            }
            "requestPermissions" -> main.post {
                if (pendingPermissionResult != null) {
                    result.error("busy", "Permission request already active", null)
                    return@post
                }
                try {
                    pendingPermissionResult = result
                    val intent = permissionContract.createIntent(activity, PERMISSIONS.toSet())
                    @Suppress("DEPRECATION")
                    activity.startActivityForResult(intent, REQUEST_CODE)
                } catch (e: Exception) {
                    pendingPermissionResult = null
                    result.error("failed", e.message ?: "Permission request failed", null)
                }
            }
            "initialSync" -> {
                val days = call.argument<Int>("days") ?: 30
                runSuspend(result) {
                    val client = HealthConnectClient.getOrCreate(appContext)
                    val records = readAll(client, days)
                    val token = client.getChangesToken(
                        ChangesTokenRequest(RECORD_TYPES, emptySet())
                    )
                    mapOf("records" to records, "token" to token)
                }
            }
            "changes" -> {
                val token = call.argument<String>("token") ?: ""
                if (token.isEmpty()) {
                    result.error("token", "Missing changes token", null)
                    return
                }
                runSuspend(result) {
                    val client = HealthConnectClient.getOrCreate(appContext)
                    val response = client.getChanges(token)
                    val upserts = ArrayList<Map<String, Any?>>()
                    val deletions = ArrayList<String>()
                    for (change in response.changes) {
                        when (change) {
                            is UpsertionChange -> toMap(change.record)?.let { upserts.add(it) }
                            is DeletionChange -> deletions.add(change.recordId)
                        }
                    }
                    mapOf(
                        "changes" to upserts,
                        "deletions" to deletions,
                        "nextToken" to response.nextChangesToken,
                        "hasMore" to response.hasMore,
                        "expired" to response.changesTokenExpired,
                    )
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun <T> runSuspend(result: MethodChannel.Result, block: suspend () -> T) {
        block.startCoroutine(object : Continuation<T> {
            override val context = EmptyCoroutineContext
            override fun resumeWith(resumeResult: Result<T>) {
                main.post {
                    resumeResult.fold(
                        onSuccess = { result.success(it) },
                        onFailure = { error ->
                            val message = error.message ?: "Health Connect error"
                            val code = if (message.contains("permission", ignoreCase = true)) "permission" else "error"
                            result.error(code, message, null)
                        },
                    )
                }
            }
        })
    }

    private suspend fun readAll(client: HealthConnectClient, days: Int): List<Map<String, Any?>> {
        val end = Instant.now()
        val start = end.minus(days.toLong().coerceIn(1L, 365L), ChronoUnit.DAYS)
        val filter = TimeRangeFilter.between(start, end)
        val out = ArrayList<Map<String, Any?>>()
        readType(client, StepsRecord::class, filter) { out.add(toMap(it)!!) }
        readType(client, HydrationRecord::class, filter) { out.add(toMap(it)!!) }
        readType(client, SleepSessionRecord::class, filter) { out.add(toMap(it)!!) }
        readType(client, WeightRecord::class, filter) { out.add(toMap(it)!!) }
        readType(client, BloodGlucoseRecord::class, filter) { out.add(toMap(it)!!) }
        return out
    }

    private suspend fun <T : Record> readType(
        client: HealthConnectClient,
        type: KClass<T>,
        filter: TimeRangeFilter,
        onRecord: (T) -> Unit,
    ) {
        var pageToken: String? = null
        do {
            val response = client.readRecords(
                ReadRecordsRequest(type, filter, emptySet(), true, 1000, pageToken)
            )
            for (record in response.records) onRecord(record)
            pageToken = response.pageToken
        } while (pageToken != null)
    }

    private fun toMap(record: Record): Map<String, Any?>? {
        val metadata = record.metadata
        val id = metadata.id ?: return null
        val source = metadata.dataOrigin.packageName
        val modified = metadata.lastModifiedTime.toEpochMilli()
        return when (record) {
            is StepsRecord -> base(
                "steps", id, source, modified,
                record.startTime.toEpochMilli(), record.endTime.toEpochMilli(), record.count.toDouble(),
            )
            is HydrationRecord -> base(
                "hydration", id, source, modified,
                record.startTime.toEpochMilli(), record.endTime.toEpochMilli(), record.volume.inMilliliters,
            )
            is SleepSessionRecord -> base(
                "sleep", id, source, modified,
                record.startTime.toEpochMilli(), record.endTime.toEpochMilli(),
                (record.endTime.toEpochMilli() - record.startTime.toEpochMilli()) / 3600000.0,
            )
            is WeightRecord -> base(
                "weight", id, source, modified,
                record.time.toEpochMilli(), record.time.toEpochMilli(), record.weight.inKilograms,
            )
            is BloodGlucoseRecord -> base(
                "glucose", id, source, modified,
                record.time.toEpochMilli(), record.time.toEpochMilli(), record.level.inMilligramsPerDeciliter,
            )
            else -> null
        }
    }

    private fun base(
        type: String,
        id: String,
        source: String,
        modified: Long,
        start: Long,
        end: Long,
        value: Double,
    ): Map<String, Any?> = linkedMapOf(
        "type" to type,
        "id" to id,
        "source" to source,
        "modified" to modified,
        "start" to start,
        "end" to end,
        "value" to value,
    )

    companion object {
        const val REQUEST_CODE = 9127
        private const val READ_STEPS = "android.permission.health.READ_STEPS"
        private const val READ_SLEEP = "android.permission.health.READ_SLEEP"
        private const val READ_WEIGHT = "android.permission.health.READ_WEIGHT"
        private const val READ_HYDRATION = "android.permission.health.READ_HYDRATION"
        private const val READ_BLOOD_GLUCOSE = "android.permission.health.READ_BLOOD_GLUCOSE"

        val PERMISSIONS: List<String> = listOf(
            READ_STEPS, READ_SLEEP, READ_WEIGHT, READ_HYDRATION, READ_BLOOD_GLUCOSE,
        )

        private val RECORD_TYPES: Set<KClass<out Record>> = setOf(
            StepsRecord::class,
            SleepSessionRecord::class,
            WeightRecord::class,
            HydrationRecord::class,
            BloodGlucoseRecord::class,
        )
    }
}
