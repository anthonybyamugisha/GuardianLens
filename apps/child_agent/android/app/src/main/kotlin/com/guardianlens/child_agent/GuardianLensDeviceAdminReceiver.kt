package com.guardianlens.child_agent

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent

/**
 * Minimal device admin receiver used to discourage and block removal of the
 * child app while a parent is monitoring the device. The app only requests the
 * admin policy needed for uninstall protection; it never locks the screen or
 * wipes data.
 */
class GuardianLensDeviceAdminReceiver : DeviceAdminReceiver() {
    override fun onDisableRequested(context: Context, intent: Intent): CharSequence {
        return "GuardianLens is protecting this device for your parent. " +
            "Removing device protection may stop monitoring."
    }

    override fun onDisabled(context: Context, intent: Intent) {
        // The system deactivated admin protection from Settings. When the app
        // is a device owner the block is managed by the system and cannot be
        // turned off here without the owner itself.
        super.onDisabled(context, intent)
    }
}
