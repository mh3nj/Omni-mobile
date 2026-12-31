package com.example.omni.wear

import android.content.Context
import android.util.Log
import com.google.android.gms.tasks.Tasks
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import java.util.UUID
import java.util.concurrent.TimeUnit

/** Cached phone summary shown by the tile and complication. */
object WearState {
    private const val PREFS = "omni_wear_state"
    private const val KEY_TASKS = "tasks"
    private const val KEY_WATER = "water"

    fun getTasks(context: Context): Int =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt(KEY_TASKS, 0)

    fun getWater(context: Context): Int =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt(KEY_WATER, 0)

    fun setSummary(context: Context, tasks: Int, water: Int) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putInt(KEY_TASKS, tasks)
            .putInt(KEY_WATER, water)
            .apply()
    }
}

/**
 * Offline queue for log commands. Each command is a Data Layer item under
 * `/omni/queue/<uuid>` held by the Wearable Data Layer until the phone is
 * reachable, then drained by the phone app into local storage.
 */
object WearQueue {
    private const val TAG = "OmniWear"

    fun enqueue(context: Context, cmd: String): Boolean {
        val clean = cmd.trim()
        if (clean.isEmpty()) return false
        return try {
            val request = PutDataMapRequest.create("/omni/queue/${UUID.randomUUID()}")
            request.dataMap.putString("cmd", clean)
            request.dataMap.putLong("ts", System.currentTimeMillis())
            val uri = request.uri
            val task = Wearable.getDataClient(context.applicationContext)
                .putDataItem(request.asPutDataRequest().setUrgent())
            val item = Tasks.await(task, 8, TimeUnit.SECONDS)
            Log.i(TAG, "queued $clean at ${item.uri} (local $uri)")
            item.uri != null
        } catch (e: Exception) {
            Log.w(TAG, "queue failed for $clean: ${e.javaClass.simpleName}: ${e.message}", e)
            false
        }
    }
}
