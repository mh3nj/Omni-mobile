package com.example.omni

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Host activity. Handles deep links (omni://quick-log, omni://ai, omni://body,
 * omni://lifestyle, omni://medical, omni://smart, omni://extra, omni://settings),
 * pushes today's summary to the home screen widget and the Wear OS companion,
 * drains queued watch logs, and hosts the Health Connect bridge.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "omni/native"
    private var channel: MethodChannel? = null
    private var pendingLink: String? = null
    private var healthBridge: HealthConnectBridge? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Keep the system keyboard open and let adjustResize shrink the Flutter
        // view instead of dismissing the IME when a field gains focus.
        window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE or WindowManager.LayoutParams.SOFT_INPUT_STATE_UNSPECIFIED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(true)
        }
        pendingLink = linkFromIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        healthBridge = HealthConnectBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialLink" -> {
                    val link = pendingLink ?: linkFromIntent(intent)
                    pendingLink = null
                    result.success(link)
                }
                "updateWidget" -> {
                    val water = call.argument<Int>("water") ?: 0
                    val sleep = call.argument<Double>("sleep") ?: 0.0
                    val glucose = call.argument<Double>("glucose") ?: 0.0
                    val updated = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
                    OmniWidgetUpdater.update(applicationContext, water, sleep, glucose, updated)
                    result.success(true)
                }
                "drainWearQueue" -> {
                    result.success(WearQueueStore.drain(applicationContext))
                }
                "updateWearSummary" -> {
                    val tasks = call.argument<Int>("tasks") ?: 0
                    val water = call.argument<Int>("water") ?: 0
                    WearQueueStore.sendSummary(applicationContext, tasks, water)
                    result.success(true)
                }
                "requestReminderPermission" -> {
                    ReminderScheduler.requestPermission(this)
                    result.success(true)
                }
                "scheduleReminder" -> {
                    val id = call.argument<String>("id") ?: ""
                    val title = call.argument<String>("title") ?: "Omni reminder"
                    val hour = call.argument<Int>("hour") ?: 9
                    val minute = call.argument<Int>("minute") ?: 0
                    if (id.isNotEmpty()) ReminderScheduler.schedule(applicationContext, id, title, hour, minute)
                    result.success(true)
                }
                "cancelReminder" -> {
                    val id = call.argument<String>("id") ?: ""
                    if (id.isNotEmpty()) ReminderScheduler.cancel(applicationContext, id)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = linkFromIntent(intent) ?: return
        channel?.invokeMethod("onLink", link)
    }

    @Deprecated("Uses the platform activity result callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        healthBridge?.onActivityResult(requestCode, resultCode, data)
    }

    private fun linkFromIntent(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val data = intent.data ?: return null
        if (data.scheme != "omni") return null
        return data.host ?: data.getQueryParameter("action")
    }
}
