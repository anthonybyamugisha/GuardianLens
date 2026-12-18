package com.guardianlens.child_agent

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.graphics.Bitmap
import android.os.Build
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import org.json.JSONObject
import java.time.Instant
import java.time.ZoneId
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit

/// System-bound accessibility service that keeps monitoring alive after the
/// Flutter activity is closed. It only inspects packages selected by the
/// parent's rule, stores no frames or OCR text, and reports derived metadata.
class GuardianLensMonitorService : AccessibilityService() {

    private lateinit var store: NativeMonitorStore
    private val api = NativeMonitorApi()
    private val screenshotExecutor = Executors.newSingleThreadExecutor { thread ->
        Thread(thread, "guardianlens-screenshot")
    }
    private val inferenceExecutor = Executors.newSingleThreadExecutor { thread ->
        Thread(thread, "guardianlens-inference")
    }
    private val networkExecutor = Executors.newSingleThreadExecutor { thread ->
        Thread(thread, "guardianlens-network")
    }
    private val scheduledExecutor: ScheduledExecutorService =
        Executors.newSingleThreadScheduledExecutor { thread ->
            Thread(thread, "guardianlens-schedule")
        }

    @Volatile
    private var config: NativeConfig? = null

    @Volatile
    private var moderator: NativeModerator? = null

    @Volatile
    private var lastCaptureAt = 0L

    @Volatile
    private var lastHash: Long? = null

    @Volatile
    private var lastForegroundPackage: String? = null

    @Volatile
    private var lastUsageTickAt = 0L

    private var scheduled = false

    override fun onCreate() {
        super.onCreate()
        store = NativeMonitorStore(this)
        instance = this
        postActiveNotification()
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        isRunning = true
        serviceInfo = AccessibilityServiceInfo().apply {
            eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            notificationTimeout = 1_000
        }
        config = store.loadConfig()
        lastUsageTickAt = System.currentTimeMillis()
        scheduledExecutor.execute { ensureModerator() }
        scheduleTasks()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return

        val requestedTypes =
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
        if (event.eventType and requestedTypes == 0) return

        val packageName = event.packageName?.toString() ?: return
        if (packageName != this.packageName) {
            lastForegroundPackage = packageName
        }

        val current = config ?: return
        if (!current.enabled || !current.monitoringEnabled) return
        if (packageName == this.packageName) return
        if (!current.monitoredPackages.contains(packageName)) return
        if (!isPackageAllowed(current, packageName, System.currentTimeMillis())) return

        val now = SystemClock.uptimeMillis()
        val intervalMs = current.sampleIntervalSeconds * 1_000L
        if (now - lastCaptureAt < intervalMs) return
        lastCaptureAt = now

        val windowId = event.windowId
        screenshotExecutor.execute {
            requestScreenshot(windowId, packageName, current, allowFallback = true)
        }
    }

    override fun onInterrupt() {
        // The system calls this when it temporarily interrupts feedback.
    }

    override fun onDestroy() {
        isRunning = false
        instance = null
        moderator?.close()
        listOf(screenshotExecutor, inferenceExecutor, networkExecutor, scheduledExecutor)
            .forEach { it.shutdownNow() }
        val manager = getSystemService(NotificationManager::class.java)
        manager?.cancel(NOTIFICATION_ID)
        super.onDestroy()
    }

    private fun scheduleTasks() {
        if (scheduled) return
        scheduled = true

        scheduledExecutor.scheduleAtFixedRate(
            { refreshConfig() },
            10,
            60,
            TimeUnit.SECONDS,
        )
        scheduledExecutor.scheduleAtFixedRate(
            { sendHeartbeat() },
            5,
            60,
            TimeUnit.SECONDS,
        )
        scheduledExecutor.scheduleAtFixedRate(
            { flushPendingEvents() },
            15,
            30,
            TimeUnit.SECONDS,
        )
        scheduledExecutor.scheduleAtFixedRate(
            { trackUsage() },
            15,
            15,
            TimeUnit.SECONDS,
        )
    }

    private fun ensureModerator() {
        if (moderator == null) {
            synchronized(this) {
                if (moderator == null) {
                    moderator = runCatching { NativeModerator(applicationContext) }.getOrNull()
                }
            }
        }
    }

    private fun refreshConfig() {
        val current = store.loadConfig() ?: return
        try {
            val rule = api.fetchRule(current)
            if (rule.length() == 0) return
            // Parent pause/resume can change while Flutter is closed. App
            // schedules and daily limits are enforced per-package below.
            val monitoringEnabled = rule.optBoolean("monitoring_enabled", true)
            store.saveConfig(
                baseUrl = current.baseUrl,
                credential = current.credential,
                ruleJson = rule.toString(),
                enabled = monitoringEnabled,
            )
            config = store.loadConfig()
            if (rule.optBoolean("needs_acknowledgement")) {
                config?.let { api.acknowledgeRule(it, rule.optInt("version")) }
            }
        } catch (_: UnauthorizedException) {
            handleUnauthorized()
        } catch (_: Exception) {
            // Keep the last known rule while offline.
        }
    }

    private fun sendHeartbeat() {
        val current = config ?: return
        // A schedule pause is intentional: keep reporting liveness so the
        // parent does not get a false "monitoring stopped" alert. A parent
        // pause clears monitoring_enabled and therefore stops heartbeats.
        if (!current.monitoringEnabled) return
        try {
            api.sendHeartbeat(current)
        } catch (_: UnauthorizedException) {
            handleUnauthorized()
        } catch (_: Exception) {
            // The queued-event worker will retry on its own schedule.
        }
    }

    /// Clears the revoked credential and all stored session state so the
    /// service stops working immediately, even while Flutter is closed.
    private fun handleUnauthorized() {
        store.clearSessionData()
        config = null
        lastForegroundPackage = null
        lastUsageTickAt = 0L
        lastHash = null
        val manager = getSystemService(NotificationManager::class.java)
        manager?.cancel(NOTIFICATION_ID)
    }

    private fun isPackageAllowed(
        current: NativeConfig,
        packageName: String,
        nowMillis: Long,
    ): Boolean {
        val control = current.appControls[packageName] ?: return true
        val local = Instant.ofEpochMilli(nowMillis).atZone(ZoneId.systemDefault())
        val minute = local.hour * 60 + local.minute
        if (control.startMinute != null && control.endMinute != null) {
            if (minute < control.startMinute || minute >= control.endMinute) {
                return false
            }
        }
        val limit = control.dailyLimitMinutes ?: return true
        val day = local.toLocalDate().toString()
        return store.usageSeconds(day, packageName) < limit * 60L
    }

    /// Accumulates foreground time for the monitored app and stores it in the
    /// same shared usage record the Flutter gate reads.
    private fun trackUsage() {
        try {
            val now = System.currentTimeMillis()
            val previous = lastUsageTickAt
            lastUsageTickAt = now
            val current = config ?: return
            if (previous <= 0 || !current.enabled || !current.monitoringEnabled) {
                return
            }
            val packageName = lastForegroundPackage ?: return
            if (!current.monitoredPackages.contains(packageName)) return
            if (!isPackageAllowed(current, packageName, now)) return
            val elapsedSeconds = (now - previous).coerceIn(0, 60_000) / 1000
            if (elapsedSeconds > 0) {
                val local = Instant.ofEpochMilli(now).atZone(ZoneId.systemDefault())
                store.addUsage(local.toLocalDate().toString(), packageName, elapsedSeconds)
            }
        } catch (_: Exception) {
            // Usage accounting must never stop the scheduler.
        }
    }

    private fun requestScreenshot(
        windowId: Int,
        packageName: String,
        current: NativeConfig,
        allowFallback: Boolean,
    ) {
        val callback = screenshotCallback(packageName, current, allowFallback)
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                takeScreenshotOfWindow(windowId, screenshotExecutor, callback)
            } else {
                takeScreenshot(0, screenshotExecutor, callback)
            }
        } catch (_: Exception) {
            // Invalid or transient window state; the next event will retry.
        }
    }

    private fun screenshotCallback(
        packageName: String,
        current: NativeConfig,
        allowFallback: Boolean,
    ) = object : AccessibilityService.TakeScreenshotCallback {
        override fun onSuccess(result: AccessibilityService.ScreenshotResult) {
            processScreenshot(result, packageName, current)
        }

        override fun onFailure(errorCode: Int) {
            if (allowFallback && Build.VERSION.SDK_INT >= 34 &&
                errorCode == AccessibilityService.ERROR_TAKE_SCREENSHOT_INVALID_WINDOW
            ) {
                screenshotExecutor.execute {
                    requestScreenshot(0, packageName, current, allowFallback = false)
                }
            }
            // SECURE_WINDOW means "unavailable", never "safe". No event is stored.
        }
    }

    private fun processScreenshot(
        result: AccessibilityService.ScreenshotResult,
        packageName: String,
        current: NativeConfig,
    ) {
        val buffer = result.hardwareBuffer
        var wrapped: Bitmap? = null
        var bitmap: Bitmap? = null
        try {
            wrapped = Bitmap.wrapHardwareBuffer(buffer, result.colorSpace)
            bitmap = wrapped?.copy(Bitmap.Config.ARGB_8888, false) ?: return
        } catch (_: Exception) {
            return
        } finally {
            wrapped?.recycle()
            buffer.close()
        }

        val frame = bitmap ?: return
        inferenceExecutor.execute {
            try {
                val hash = averageHash(frame)
                val previous = lastHash
                if (previous != null && hammingDistance(hash, previous) <= 2) {
                    frame.recycle()
                    return@execute
                }
                lastHash = hash

                ensureModerator()
                val verdict = moderator?.classify(frame, current.threshold)
                frame.recycle()
                if (verdict?.isUnsafe == true) {
                    enqueueUnsafeEvent(
                        packageName = packageName,
                        probability = verdict.probability,
                        threshold = current.threshold,
                        inferenceMs = verdict.elapsedMs,
                    )
                    networkExecutor.execute { flushPendingEvents() }
                }
            } catch (_: Exception) {
                if (!frame.isRecycled) frame.recycle()
            }
        }
    }

    private fun enqueueUnsafeEvent(
        packageName: String,
        probability: Float,
        threshold: Float,
        inferenceMs: Long,
    ) {
        // Drop late results after unpairing cleared the session.
        if (config == null) return
        val details = JSONObject()
            .put("model", "moderator_int8")
            .put("capture", "accessibility")
            .put("package", packageName)
            .put("inference_ms", inferenceMs)

        val event = JSONObject()
            .put("event_id", UUID.randomUUID().toString())
            .put("occurred_at", Instant.now().toString())
            .put("category", "sexual")
            .put("risk_level", riskLevel(probability))
            .put("probability", probability.toDouble())
            .put("threshold", threshold.toDouble())
            .put("decision_reason", "visual")
            .put("warning_shown", false)
            .put("details", details)

        store.enqueueEvent(event)
    }

    private fun flushPendingEvents() {
        val current = config ?: return
        val events = store.loadEvents()
        for (index in events.length() - 1 downTo 0) {
            val event = events.optJSONObject(index) ?: continue
            try {
                api.submitEvent(current, event)
                events.remove(index)
                store.saveEvents(events)
            } catch (_: UnauthorizedException) {
                handleUnauthorized()
                return
            } catch (_: Exception) {
                // Keep the event for the next retry.
            }
        }
    }

    private fun averageHash(bitmap: Bitmap): Long {
        val small = Bitmap.createScaledBitmap(bitmap, 8, 8, true)
        val pixels = IntArray(64)
        small.getPixels(pixels, 0, 8, 0, 0, 8, 8)
        val values = IntArray(64) { index ->
            (pixels[index] shr 16) and 0xFF
        }
        val average = values.sum().toFloat() / values.size
        var hash = 0L
        for (index in values.indices) {
            if (values[index] >= average) {
                hash = hash or (1L shl index)
            }
        }
        if (small !== bitmap) small.recycle()
        return hash
    }

    private fun hammingDistance(left: Long, right: Long): Int =
        java.lang.Long.bitCount(left xor right)

    private fun riskLevel(probability: Float): String = when {
        probability >= 0.85f -> "high"
        probability >= 0.60f -> "medium"
        else -> "low"
    }

    private fun postActiveNotification() {
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "GuardianLens protection",
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
        }
        val notification: Notification = Notification.Builder(this, CHANNEL_ID)
            .setContentTitle("GuardianLens protection is active")
            .setContentText("Checking the apps your parent selected")
            .setSmallIcon(android.R.drawable.ic_menu_view)
            .setOngoing(true)
            .build()
        manager.notify(NOTIFICATION_ID, notification)
    }

    companion object {
        private const val CHANNEL_ID = "guardianlens_monitor"
        private const val NOTIFICATION_ID = 7312

        @Volatile
        var isRunning = false
            private set

        @Volatile
        private var instance: GuardianLensMonitorService? = null

        /// Called by the Flutter activity after the child changes Start/Stop.
        /// The service runs in the same process, so this avoids waiting for the
        /// next 60-second poll before heartbeats begin or end.
        fun refreshFromUi() {
            val service = instance ?: return
            service.scheduledExecutor.execute {
                service.config = service.store.loadConfig()
                if (service.config == null) {
                    service.lastForegroundPackage = null
                    service.lastUsageTickAt = 0L
                } else {
                    service.sendHeartbeat()
                }
            }
        }
    }
}
