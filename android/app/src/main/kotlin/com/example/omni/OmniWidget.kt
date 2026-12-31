package com.example.omni

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceModifier
import androidx.glance.GlanceTheme
import androidx.glance.LocalContext
import androidx.glance.action.clickable
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider

private const val WIDGET_PREFS = "omni_widget"
private const val KEY_WATER = "water"
private const val KEY_SLEEP = "sleep"
private const val KEY_GLUCOSE = "glucose"
private const val KEY_UPDATED = "updated"

/** Writes today's summary from Flutter into the widget and refreshes it. */
object OmniWidgetUpdater {
    fun update(ctx: Context, waterMl: Int, sleepHours: Double, glucoseMgDl: Double, updated: String) {
        ctx.getSharedPreferences(WIDGET_PREFS, Context.MODE_PRIVATE).edit()
            .putInt(KEY_WATER, waterMl)
            .putString(KEY_SLEEP, if (sleepHours > 0) "%.1f".format(sleepHours) else "")
            .putString(KEY_GLUCOSE, if (glucoseMgDl > 0) "%.0f".format(glucoseMgDl) else "")
            .putString(KEY_UPDATED, updated)
            .apply()
        val manager = AppWidgetManager.getInstance(ctx)
        val ids = manager.getAppWidgetIds(ComponentName(ctx, OmniTodayWidgetReceiver::class.java))
        if (ids.isNotEmpty()) {
            val intent = Intent(ctx, OmniTodayWidgetReceiver::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            ctx.sendBroadcast(intent)
        }
    }
}

class OmniTodayWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: androidx.glance.GlanceId) {
        val prefs = context.getSharedPreferences(WIDGET_PREFS, Context.MODE_PRIVATE)
        val water = prefs.getInt(KEY_WATER, 0)
        val sleep = prefs.getString(KEY_SLEEP, "") ?: ""
        val glucose = prefs.getString(KEY_GLUCOSE, "") ?: ""
        val updated = prefs.getString(KEY_UPDATED, "") ?: ""
        provideContent {
            GlanceTheme {
                WidgetContent(water, sleep, glucose, updated)
            }
        }
    }
}

@Composable
private fun WidgetContent(water: Int, sleep: String, glucose: String, updated: String) {
    val ctx = LocalContext.current
    val openQuickLog = actionStartActivity(
        Intent(ctx, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            data = Uri.parse("omni://quick-log")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
    )
    val openApp = actionStartActivity(
        Intent(ctx, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
    )
    val bg = ColorProvider(Color(0xFF1F9D78))
    val ink = ColorProvider(Color(0xFFFFFFFF))
    val softInk = ColorProvider(Color(0xFFD8F3EA))

    Column(
        modifier = GlanceModifier
            .fillMaxSize()
            .background(bg)
            .padding(14.dp)
            .clickable(openApp),
        verticalAlignment = Alignment.Top
    ) {
        Row(
            modifier = GlanceModifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "Omni",
                style = TextStyle(color = ink, fontSize = 16.sp, fontWeight = FontWeight.Bold)
            )
            Spacer(GlanceModifier.defaultWeight())
            if (updated.isNotEmpty()) {
                Text(
                    text = updated,
                    style = TextStyle(color = softInk, fontSize = 11.sp)
                )
            }
        }
        Spacer(GlanceModifier.height(8.dp))
        Text(
            text = "${ctx.getString(R.string.widget_water)}: $water ml",
            style = TextStyle(color = ink, fontSize = 13.sp)
        )
        if (sleep.isNotEmpty()) {
            Text(
                text = "${ctx.getString(R.string.widget_sleep)}: $sleep h",
                style = TextStyle(color = ink, fontSize = 13.sp)
            )
        }
        if (glucose.isNotEmpty()) {
            Text(
                text = "${ctx.getString(R.string.widget_glucose)}: $glucose mg/dL",
                style = TextStyle(color = ink, fontSize = 13.sp)
            )
        }
        Spacer(GlanceModifier.height(8.dp))
        Text(
            text = ctx.getString(R.string.widget_log),
            modifier = GlanceModifier
                .background(ColorProvider(Color(0x33FFFFFF)))
                .padding(horizontal = 12.dp, vertical = 6.dp)
                .clickable(openQuickLog),
            style = TextStyle(color = ink, fontSize = 13.sp, fontWeight = FontWeight.Medium)
        )
    }
}

class OmniTodayWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = OmniTodayWidget()
}
