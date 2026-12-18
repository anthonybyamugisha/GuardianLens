package com.guardianlens.child_agent

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context

/**
 * Best-effort uninstall protection for the child app.
 *
 * An active Device Admin prevents normal uninstall until it is deactivated in
 * Android Settings. When the app has been provisioned as Device Owner (for
 * example via `adb shell dpm set-device-owner`), Android also allows the app
 * to call [DevicePolicyManager.setUninstallBlocked] so removal is blocked
 * outright.
 */
object DeviceProtection {
    fun adminComponent(context: Context): ComponentName =
        ComponentName(
            context.applicationContext,
            GuardianLensDeviceAdminReceiver::class.java,
        )

    private fun policyManager(context: Context): DevicePolicyManager =
        context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager

    fun isAdminActive(context: Context): Boolean = try {
        policyManager(context).isAdminActive(adminComponent(context))
    } catch (_: Exception) {
        false
    }

    fun isDeviceOwner(context: Context): Boolean = try {
        policyManager(context).isDeviceOwnerApp(context.applicationContext.packageName)
    } catch (_: Exception) {
        false
    }

    fun setUninstallBlocked(context: Context, blocked: Boolean): Boolean {
        val manager = policyManager(context)
        val admin = adminComponent(context)
        return try {
            manager.setUninstallBlocked(admin, context.applicationContext.packageName, blocked)
            true
        } catch (_: SecurityException) {
            // Only Device Owner / Profile Owner can block uninstall directly.
            false
        } catch (_: Exception) {
            false
        }
    }

    fun isUninstallBlocked(context: Context): Boolean = try {
        policyManager(context).isUninstallBlocked(
            adminComponent(context),
            context.applicationContext.packageName,
        )
    } catch (_: Exception) {
        false
    }
}
