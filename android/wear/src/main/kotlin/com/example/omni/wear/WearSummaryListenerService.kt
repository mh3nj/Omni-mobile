package com.example.omni.wear

import android.content.ComponentName
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.WearableListenerService
import androidx.wear.tiles.TileService
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester

/**
 * Receives the phone summary (`/omni/summary`) and refreshes the tile and
 * complication data sources.
 */
class WearSummaryListenerService : WearableListenerService() {
    override fun onDataChanged(dataEvents: DataEventBuffer) {
        var changed = false
        for (event in dataEvents) {
            if (event.type != DataEvent.TYPE_CHANGED) continue
            val path = event.dataItem.uri.path ?: continue
            if (path != "/omni/summary") continue
            val map = DataMapItem.fromDataItem(event.dataItem).dataMap
            WearState.setSummary(
                applicationContext,
                map.getInt("tasks", 0),
                map.getInt("water", 0),
            )
            changed = true
        }
        if (!changed) return
        try {
            TileService.getUpdater(applicationContext).requestUpdate(OmniWearTileService::class.java)
        } catch (_: Exception) {
        }
        try {
            val component = ComponentName(applicationContext, OmniTaskComplicationService::class.java)
            ComplicationDataSourceUpdateRequester.create(applicationContext, component).requestUpdateAll()
        } catch (_: Exception) {
        }
    }
}
