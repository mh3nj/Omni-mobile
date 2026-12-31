package com.example.omni

import android.content.Context
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import org.json.JSONObject
import java.util.UUID

/** Local store for log commands sent from the companion Wear OS app. */
object WearQueueStore {
    private const val PREFS = "omni_wear_queue"
    private const val KEY = "items"

    fun add(context: Context, itemJson: String) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val current = prefs.getStringSet(KEY, emptySet())?.toMutableSet() ?: mutableSetOf()
        current.add(itemJson)
        if (current.size > 500) {
            val trimmed = current.toList().takeLast(500).toSet()
            prefs.edit().putStringSet(KEY, trimmed).apply()
        } else {
            prefs.edit().putStringSet(KEY, current).apply()
        }
    }

    @Suppress("UNCHECKED_CAST")
    fun drain(context: Context): List<Map<String, Any>> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = prefs.getStringSet(KEY, emptySet())?.toList() ?: emptyList()
        prefs.edit().remove(KEY).apply()
        val items = ArrayList<Map<String, Any>>()
        for (entry in raw) {
            try {
                val obj = JSONObject(entry)
                val cmd = obj.optString("cmd", "").trim()
                if (cmd.isEmpty()) continue
                items.add(
                    mapOf(
                        "id" to obj.optString("id", ""),
                        "cmd" to cmd,
                        "ts" to obj.optLong("ts", 0L),
                    )
                )
            } catch (_: Exception) {
            }
        }
        items.sortBy { (it["ts"] as? Long) ?: 0L }
        return items
    }

    /** Pushes task count and today's water to the watch summary data item. */
    fun sendSummary(context: Context, tasks: Int, water: Int) {
        try {
            val request = PutDataMapRequest.create("/omni/summary")
            val map = request.dataMap
            map.putInt("tasks", tasks)
            map.putInt("water", water)
            map.putLong("updatedAt", System.currentTimeMillis())
            Wearable.getDataClient(context.applicationContext)
                .putDataItem(request.asPutDataRequest().setUrgent())
        } catch (_: Exception) {
        }
    }
}

/**
 * Receives queued log commands from the Wear OS app (`/omni/queue/<uuid>`).
 * Commands stay in SharedPreferences until Flutter drains them on resume.
 */
class OmniWearableListenerService : WearableListenerService() {
    override fun onDataChanged(dataEvents: DataEventBuffer) {
        val client = Wearable.getDataClient(applicationContext)
        for (event in dataEvents) {
            if (event.type != DataEvent.TYPE_CHANGED) continue
            val uri = event.dataItem.uri
            val path = uri.path ?: continue
            if (!path.startsWith("/omni/queue/")) continue
            val map = DataMapItem.fromDataItem(event.dataItem).dataMap
            val cmd = map.getString("cmd")?.trim().orEmpty()
            if (cmd.isEmpty()) continue
            val ts = map.getLong("ts", System.currentTimeMillis())
            val id = uri.lastPathSegment ?: UUID.randomUUID().toString()
            val json = JSONObject()
                .put("id", id)
                .put("cmd", cmd)
                .put("ts", ts)
                .toString()
            WearQueueStore.add(applicationContext, json)
            try {
                client.deleteDataItems(uri)
            } catch (_: Exception) {
            }
        }
    }
}
