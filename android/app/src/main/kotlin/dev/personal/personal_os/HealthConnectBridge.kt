package dev.personal.personal_os

import android.util.Log
import androidx.activity.result.ActivityResultLauncher
import androidx.fragment.app.FragmentActivity
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlin.math.roundToLong

/**
 * Native Android Health Connect bridge for Organizer.
 * Reads sleep sessions, workouts, weight, and steps synced by Mi Fitness / Zepp Life (Mi Band).
 */
class HealthConnectBridge(private val activity: FragmentActivity) :
    MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "dev.personal.personal_os/health_connect"
        private const val TAG = "HealthConnectBridge"

        val PERMISSIONS: Set<String> = setOf(
            HealthPermission.getReadPermission(SleepSessionRecord::class),
            HealthPermission.getReadPermission(ExerciseSessionRecord::class),
            HealthPermission.getReadPermission(WeightRecord::class),
            HealthPermission.getReadPermission(StepsRecord::class),
        )
    }

    private val job = SupervisorJob()
    private val scope = CoroutineScope(job + Dispatchers.Main.immediate)
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var permissionLauncher: ActivityResultLauncher<Set<String>>? = null

    fun registerActivityResult() {
        if (permissionLauncher != null) return
        try {
            val contract = PermissionController.createRequestPermissionResultContract()
            permissionLauncher = activity.registerForActivityResult(contract) { granted ->
                val pending = pendingPermissionResult
                pendingPermissionResult = null
                if (pending != null) {
                    pending.success(granted.contains(HealthPermission.getReadPermission(SleepSessionRecord::class)))
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "registerActivityResult failed", e)
            permissionLauncher = null
        }
    }

    fun dispose() {
        pendingPermissionResult = null
        job.cancel()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(availabilityString())
            "hasPermissions" -> checkPermissions(result)
            "requestPermissions" -> requestPermissions(result)
            "syncRecentDays" -> {
                val days = (call.argument<Int>("days") ?: 3).coerceIn(1, 30)
                syncRecentDays(days, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun availabilityString(): String {
        return try {
            when (HealthConnectClient.getSdkStatus(activity)) {
                HealthConnectClient.SDK_AVAILABLE -> "available"
                HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "update_required"
                else -> "unavailable"
            }
        } catch (e: Exception) {
            Log.w(TAG, "getSdkStatus failed", e)
            "unavailable"
        }
    }

    private fun clientOrNull(): HealthConnectClient? {
        return try {
            if (HealthConnectClient.getSdkStatus(activity) == HealthConnectClient.SDK_AVAILABLE) {
                HealthConnectClient.getOrCreate(activity)
            } else {
                null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun checkPermissions(result: MethodChannel.Result) {
        val client = clientOrNull()
        if (client == null) {
            result.success(false)
            return
        }
        scope.launch {
            try {
                val granted = withContext(Dispatchers.IO) {
                    client.permissionController.getGrantedPermissions()
                }
                result.success(granted.contains(HealthPermission.getReadPermission(SleepSessionRecord::class)))
            } catch (e: Exception) {
                Log.w(TAG, "hasPermissions error", e)
                result.success(false)
            }
        }
    }

    private fun requestPermissions(result: MethodChannel.Result) {
        val client = clientOrNull()
        if (client == null) {
            result.success(false)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("busy", "Permission request already in progress", null)
            return
        }
        val launcher = permissionLauncher
        if (launcher == null) {
            result.success(false)
            return
        }
        pendingPermissionResult = result
        try {
            launcher.launch(PERMISSIONS)
        } catch (e: Exception) {
            pendingPermissionResult = null
            result.error("launch_failed", e.message, null)
        }
    }

    private fun syncRecentDays(days: Int, result: MethodChannel.Result) {
        val client = clientOrNull()
        if (client == null) {
            result.success(emptyList<Map<String, Any?>>())
            return
        }

        scope.launch {
            try {
                val records = withContext(Dispatchers.IO) {
                    readAggregatedDays(client, days)
                }
                result.success(records)
            } catch (e: Exception) {
                Log.w(TAG, "syncRecentDays error", e)
                result.error("sync_failed", e.message, null)
            }
        }
    }

    private suspend fun readAggregatedDays(
        client: HealthConnectClient,
        days: Int,
    ): List<Map<String, Any?>> {
        val granted = client.permissionController.getGrantedPermissions()
        val zone = ZoneId.systemDefault()
        val today = LocalDate.now(zone)
        val startInstant = today.minusDays(days.toLong()).atStartOfDay(zone).toInstant()
        val endInstant = Instant.now()
        val range = TimeRangeFilter.between(startInstant, endInstant)

        val sleepMinutesByDate = mutableMapOf<String, Long>()
        val workoutTitleByDate = mutableMapOf<String, String>()
        val weightKgByDate = mutableMapOf<String, Double>()
        val stepsByDate = mutableMapOf<String, Long>()

        if (granted.contains(HealthPermission.getReadPermission(SleepSessionRecord::class))) {
            val sleepResp = client.readRecords(
                ReadRecordsRequest(
                    recordType = SleepSessionRecord::class,
                    timeRangeFilter = range,
                ),
            )
            for (rec in sleepResp.records) {
                val dateKey = rec.endTime.atZone(zone).toLocalDate().toString()
                val mins = Duration.between(rec.startTime, rec.endTime).toMinutes().coerceAtLeast(0L)
                sleepMinutesByDate[dateKey] = (sleepMinutesByDate[dateKey] ?: 0L) + mins
            }
        }

        if (granted.contains(HealthPermission.getReadPermission(ExerciseSessionRecord::class))) {
            val exResp = client.readRecords(
                ReadRecordsRequest(
                    recordType = ExerciseSessionRecord::class,
                    timeRangeFilter = range,
                ),
            )
            for (rec in exResp.records) {
                val dateKey = rec.startTime.atZone(zone).toLocalDate().toString()
                val mins = Duration.between(rec.startTime, rec.endTime).toMinutes().coerceAtLeast(0L)
                val title = rec.title?.takeIf { it.isNotBlank() } ?: exerciseTypeLabel(rec.exerciseType)
                workoutTitleByDate[dateKey] = if (mins > 0) "$title (${mins} мин)" else title
            }
        }

        if (granted.contains(HealthPermission.getReadPermission(WeightRecord::class))) {
            val weightResp = client.readRecords(
                ReadRecordsRequest(
                    recordType = WeightRecord::class,
                    timeRangeFilter = range,
                ),
            )
            for (rec in weightResp.records) {
                val dateKey = rec.time.atZone(zone).toLocalDate().toString()
                val kg = (rec.weight.inKilograms * 10.0).roundToLong() / 10.0
                weightKgByDate[dateKey] = kg
            }
        }

        if (granted.contains(HealthPermission.getReadPermission(StepsRecord::class))) {
            val stepsResp = client.readRecords(
                ReadRecordsRequest(
                    recordType = StepsRecord::class,
                    timeRangeFilter = range,
                ),
            )
            for (rec in stepsResp.records) {
                val dateKey = rec.endTime.atZone(zone).toLocalDate().toString()
                stepsByDate[dateKey] = (stepsByDate[dateKey] ?: 0L) + rec.count
            }
        }

        val allDates = (sleepMinutesByDate.keys +
            workoutTitleByDate.keys +
            weightKgByDate.keys +
            stepsByDate.keys).toSortedSet()

        return allDates.map { dateKey ->
            val sleepMins = sleepMinutesByDate[dateKey]
            val sleepHours = if (sleepMins != null && sleepMins > 0L) {
                ((sleepMins / 60.0) * 10.0).roundToLong() / 10.0
            } else {
                null
            }
            val workout = workoutTitleByDate[dateKey]
            mapOf(
                "dateKey" to dateKey,
                "sleepHours" to sleepHours,
                "workoutFlag" to (workout != null),
                "workoutType" to workout,
                "weightKg" to weightKgByDate[dateKey],
                "steps" to stepsByDate[dateKey],
            )
        }
    }

    private fun exerciseTypeLabel(type: Int): String {
        return when (type) {
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL -> "Бег"
            ExerciseSessionRecord.EXERCISE_TYPE_WALKING -> "Ходьба"
            ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY -> "Велосипед"
            ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL,
            ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER -> "Плавание"
            ExerciseSessionRecord.EXERCISE_TYPE_WEIGHTLIFTING,
            ExerciseSessionRecord.EXERCISE_TYPE_CALISTHENICS -> "Силовая"
            ExerciseSessionRecord.EXERCISE_TYPE_YOGA -> "Йога"
            else -> "Тренировка (Mi Band)"
        }
    }
}
