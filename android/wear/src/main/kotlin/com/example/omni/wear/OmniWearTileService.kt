package com.example.omni.wear

import androidx.wear.protolayout.ActionBuilders
import androidx.wear.protolayout.ColorBuilders
import androidx.wear.protolayout.DimensionBuilders
import androidx.wear.protolayout.LayoutElementBuilders
import androidx.wear.protolayout.ModifiersBuilders
import androidx.wear.protolayout.TimelineBuilders
import androidx.wear.tiles.RequestBuilders
import androidx.wear.tiles.TileBuilders
import android.util.Log
import androidx.wear.tiles.TileService
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture

/**
 * Wear OS tile: task count, today's water, and 1-tap presets that queue log
 * commands through the Wearable Data Layer.
 */
class OmniWearTileService : TileService() {
    override fun onTileRequest(
        requestParams: RequestBuilders.TileRequest,
    ): ListenableFuture<TileBuilders.Tile> {
        val tasks = WearState.getTasks(this)
        val water = WearState.getWater(this)
        Log.i("OmniWear", "tile request tasks=$tasks water=$water")
        val column = LayoutElementBuilders.Column.Builder()
            .setHorizontalAlignment(LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER)

        column.addContent(row(getString(R.string.app_name), openLog(), 0xFF000000.toInt(), 16f))
        column.addContent(row("${getString(R.string.tasks_label)}: $tasks", openLog(), 0xFF20262E.toInt(), 15f))
        column.addContent(
            row("${getString(R.string.water_label)}: $water ${getString(R.string.ml)}", openLog(), 0xFF20262E.toInt(), 13f)
        )
        column.addContent(row(getString(R.string.water_preset), action("w 250"), 0xFF1F9D78.toInt(), 14f))
        column.addContent(row(getString(R.string.caffeine_preset), action("caf 95"), 0xFF6B4EFF.toInt(), 14f))
        column.addContent(row(getString(R.string.log_button), openLog(), 0xFF3A6EA5.toInt(), 14f))

        val layout = LayoutElementBuilders.Layout.Builder().setRoot(column.build()).build()
        val timeline = TimelineBuilders.Timeline.Builder()
            .addTimelineEntry(TimelineBuilders.TimelineEntry.Builder().setLayout(layout).build())
            .build()
        val tile = TileBuilders.Tile.Builder().setTileTimeline(timeline).build()
        return Futures.immediateFuture(tile)
    }

    private fun row(label: String, onClick: ActionBuilders.Action, color: Int, size: Float): LayoutElementBuilders.Text {
        val modifiers = ModifiersBuilders.Modifiers.Builder()
            .setClickable(
                ModifiersBuilders.Clickable.Builder()
                    .setId("omni")
                    .setOnClick(onClick)
                    .build()
            )
            .setBackground(
                ModifiersBuilders.Background.Builder()
                    .setColor(ColorBuilders.argb(color))
                    .build()
            )
            .build()
        val style = LayoutElementBuilders.FontStyle.Builder()
            .setSize(DimensionBuilders.sp(size))
            .setWeight(LayoutElementBuilders.FONT_WEIGHT_BOLD)
            .setColor(ColorBuilders.argb(0xFFFFFFFF.toInt()))
            .build()
        return LayoutElementBuilders.Text.Builder()
            .setText(label)
            .setFontStyle(style)
            .setModifiers(modifiers)
            .build()
    }

    private fun action(cmd: String): ActionBuilders.Action {
        val activity = ActionBuilders.AndroidActivity.Builder()
            .setPackageName(packageName)
            .setClassName("com.example.omni.wear.WearActionActivity")
            .addKeyToExtraMapping(
                "cmd",
                ActionBuilders.AndroidStringExtra.Builder().setValue(cmd).build()
            )
            .build()
        return ActionBuilders.LaunchAction.Builder().setAndroidActivity(activity).build()
    }

    private fun openLog(): ActionBuilders.Action {
        val activity = ActionBuilders.AndroidActivity.Builder()
            .setPackageName(packageName)
            .setClassName("com.example.omni.wear.WearLogActivity")
            .build()
        return ActionBuilders.LaunchAction.Builder().setAndroidActivity(activity).build()
    }
}
