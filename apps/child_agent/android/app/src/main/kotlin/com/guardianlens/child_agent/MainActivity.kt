package com.guardianlens.child_agent

import android.annotation.SuppressLint
import android.app.Activity
import android.app.AppOpsManager
import android.app.admin.DevicePolicyManager
import android.app.usage.UsageStatsManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private companion object {
        const val CHANNEL = "guardianlens/capture"
        const val REQUEST_CODE = 0xC0DE
        const val ADMIN_REQUEST_CODE = 0xAD01
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingAdminResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> requestCapturePermission(result)
                    "capture" -> result.success(ScreenCaptureService.captureJpeg())
                    "isRunning" -> result.success(ScreenCaptureService.isRunning)
                    "foregroundPackage" -> result.success(foregroundPackage())
                    "hasUsageAccess" -> result.success(hasUsageAccess())
                    "openUsageAccess" -> {
                        startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        result.success(true)
                    }
                    "configureMonitor" -> {
                        val store = NativeMonitorStore(this)
                        store.saveConfig(
                            baseUrl = call.argument<String>("baseUrl") ?: "",
                            credential = call.argument<String>("credential") ?: "",
                            ruleJson = call.argument<String>("ruleJson") ?: "{}",
                            enabled = call.argument<Boolean>("enabled") ?: false,
                        )
                        GuardianLensMonitorService.refreshFromUi()
                        result.success(true)
                    }
                    "setMonitorEnabled" -> {
                        NativeMonitorStore(this)
                            .setEnabled(call.argument<Boolean>("enabled") ?: false)
                        GuardianLensMonitorService.refreshFromUi()
                        result.success(true)
                    }
                    "isMonitorEnabled" ->
                        result.success(NativeMonitorStore(this).isEnabled())
                    "isNativeMonitorRunning" -> {
                        val activeConfig = NativeMonitorStore(this).loadConfig()
                        result.success(
                            GuardianLensMonitorService.isRunning &&
                                (activeConfig?.enabled ?: false) &&
                                (activeConfig?.monitoringEnabled ?: false)
                        )
                    }
                    "nativePendingCount" ->
                        result.success(NativeMonitorStore(this).pendingCount())
                    "isAccessibilityEnabled" ->
                        result.success(isAccessibilityEnabled())
                    "openAccessibilitySettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(true)
                    }
                    "isDeviceAdminActive" ->
                        result.success(DeviceProtection.isAdminActive(this))
                    "isDeviceOwner" ->
                        result.success(DeviceProtection.isDeviceOwner(this))
                    "isUninstallBlocked" ->
                        result.success(DeviceProtection.isUninstallBlocked(this))
                    "activateDeviceAdmin" -> activateDeviceAdmin(result)
                    "setUninstallBlocked" -> {
                        val blocked = call.argument<Boolean>("blocked") ?: true
                        result.success(DeviceProtection.setUninstallBlocked(this, blocked))
                    }
                    "clearMonitorData" -> {
                        NativeMonitorStore(this).clearSessionData()
                        GuardianLensMonitorService.refreshFromUi()
                        result.success(true)
                    }
                    "loadAppUsage" ->
                        result.success(NativeMonitorStore(this).loadUsageRaw())
                    "saveAppUsage" -> {
                        NativeMonitorStore(this).saveUsageRaw(
                            call.argument<String>("raw") ?: "",
                        )
                        result.success(true)
                    }
                    "clearAppUsage" -> {
                        NativeMonitorStore(this).saveUsageRaw("")
                        result.success(true)
                    }
                    "stop" -> {
                        stopService(Intent(this, ScreenCaptureService::class.java))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasUsageAccess(): Boolean {
        val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ops.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName,
            )
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName,
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    @SuppressLint("NewApi")
    private fun foregroundPackage(): String? {
        if (!hasUsageAccess()) return null
        val usage = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
            ?: return null
        val now = System.currentTimeMillis()
        val recent = usage.queryUsageStats(
            UsageStatsManager.INTERVAL_BEST,
            now - 60_000,
            now,
        ) ?: return null
        return recent.maxByOrNull { it.lastTimeUsed }?.packageName
    }

    private fun isAccessibilityEnabled(): Boolean {
        val enabledServices =
            Settings.Secure.getString(
                contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
            ) ?: return false
        val component = ComponentName(
            this,
            GuardianLensMonitorService::class.java,
        ).flattenToString()
        return enabledServices.split(':').contains(component)
    }

    private fun activateDeviceAdmin(result: MethodChannel.Result) {
        if (DeviceProtection.isAdminActive(this)) {
            if (DeviceProtection.isDeviceOwner(this)) {
                DeviceProtection.setUninstallBlocked(this, true)
            }
            result.success(true)
            return
        }
        if (pendingAdminResult != null) {
            result.error(
                "busy",
                "A device protection request is already in progress",
                null,
            )
            return
        }
        pendingAdminResult = result
        val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
            putExtra(
                DevicePolicyManager.EXTRA_DEVICE_ADMIN,
                DeviceProtection.adminComponent(this@MainActivity),
            )
            putExtra(
                DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                "Allow GuardianLens to protect this app from being removed " +
                    "while your parent is monitoring this device.",
            )
        }
        startActivityForResult(intent, ADMIN_REQUEST_CODE)
    }

    private fun requestCapturePermission(result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("busy", "A capture permission request is already in progress", null)
            return
        }
        pendingResult = result
        val manager =
            getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        startActivityForResult(manager.createScreenCaptureIntent(), REQUEST_CODE)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == ADMIN_REQUEST_CODE) {
            val result = pendingAdminResult
            pendingAdminResult = null
            val active = DeviceProtection.isAdminActive(this)
            if (active && DeviceProtection.isDeviceOwner(this)) {
                DeviceProtection.setUninstallBlocked(this, true)
            }
            result?.success(active)
            return
        }
        if (requestCode != REQUEST_CODE) return

        val result = pendingResult
        pendingResult = null

        if (resultCode == Activity.RESULT_OK && data != null) {
            val intent = Intent(this, ScreenCaptureService::class.java).apply {
                putExtra(ScreenCaptureService.EXTRA_RESULT_CODE, resultCode)
                putExtra(ScreenCaptureService.EXTRA_RESULT_DATA, data)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            result?.success(true)
        } else {
            result?.success(false)
        }
    }
}
