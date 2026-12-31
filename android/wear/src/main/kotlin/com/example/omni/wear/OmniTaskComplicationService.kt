package com.example.omni.wear

import android.app.PendingIntent
import android.content.Intent
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.LongTextComplicationData
import androidx.wear.watchface.complications.data.NoDataComplicationData
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceService
import android.util.Log
import androidx.wear.watchface.complications.datasource.ComplicationRequest

/** Watch face complication showing the open task count from the phone summary. */
class OmniTaskComplicationService : ComplicationDataSourceService() {
    override fun onComplicationRequest(
        request: ComplicationRequest,
        listener: ComplicationRequestListener,
    ) {
        Log.i("OmniWear", "complication request type=${request.complicationType}")
        listener.onComplicationData(build(request.complicationType))
    }

    override fun getPreviewData(type: ComplicationType): ComplicationData = build(type)

    private fun build(type: ComplicationType): ComplicationData {
        if (type != ComplicationType.SHORT_TEXT && type != ComplicationType.LONG_TEXT) {
            return NoDataComplicationData()
        }
        val tasks = WearState.getTasks(this)
        val water = WearState.getWater(this)
        val tap = PendingIntent.getActivity(
            this,
            0,
            Intent(this, WearLogActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val title = PlainComplicationText.Builder(getString(R.string.tasks_label)).build()
        if (type == ComplicationType.SHORT_TEXT) {
            return ShortTextComplicationData.Builder(
                PlainComplicationText.Builder("$tasks").build(),
                PlainComplicationText.Builder("$tasks ${getString(R.string.tasks_label)}").build(),
            )
                .setTitle(title)
                .setTapAction(tap)
                .build()
        }
        return LongTextComplicationData.Builder(
            PlainComplicationText.Builder(
                "$tasks ${getString(R.string.tasks_label)} · $water ${getString(R.string.ml)}"
            ).build(),
            PlainComplicationText.Builder("$tasks ${getString(R.string.tasks_label)}").build(),
        )
            .setTitle(title)
            .setTapAction(tap)
            .build()
    }
}
