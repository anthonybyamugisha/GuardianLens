package com.guardianlens.child_agent

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Restores monitoring after a reboot or app update.
 *
 * Android automatically rebinds an enabled AccessibilityService after boot.
 * This receiver wakes the native monitor (when already connected) and keeps
 * the persisted configuration/heartbeat path active; all credentials and
 * rules are stored in SharedPreferences so no user action is required after
 * the first setup.
 */
class GuardianLensBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context?, intent: Intent?) {
        if (context == null) return
        when (intent?.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                val store = NativeMonitorStore(context)
                val config = store.loadConfig() ?: return
                if (!config.enabled) return
                // No-op until the system binds the accessibility service; if it
                // is already bound, this refreshes config and sends a heartbeat
                // immediately instead of waiting for the next scheduled poll.
                GuardianLensMonitorService.refreshFromUi()
            }
        }
    }
}
