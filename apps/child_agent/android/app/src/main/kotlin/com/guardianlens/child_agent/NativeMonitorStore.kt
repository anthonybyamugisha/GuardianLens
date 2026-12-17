package com.guardianlens.child_agent

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant

/// Minimal configuration and offline event storage for the native monitor.
///
/// Only metadata is persisted. Frames and OCR text are never written here.
data class NativeConfig(
    val baseUrl: String,
    val credential: String,
    val monitoredPackages: Set<String>,
    val sampleIntervalSeconds: Int,
    val threshold: Float,
    val monitoringEnabled: Boolean,
    val enabled: Boolean,
)

class NativeMonitorStore(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences(
        PREFS_NAME,
        Context.MODE_PRIVATE,
    )

    fun saveConfig(
        baseUrl: String,
        credential: String,
        ruleJson: String,
        enabled: Boolean,
    ) {
        prefs.edit()
            .putString(KEY_BASE_URL, baseUrl.trim())
            .putString(KEY_CREDENTIAL, credential.trim())
            .putString(KEY_RULE, ruleJson)
            .putBoolean(KEY_ENABLED, enabled)
            .apply()
    }

    fun setEnabled(enabled: Boolean) {
        prefs.edit().putBoolean(KEY_ENABLED, enabled).apply()
    }

    fun isEnabled(): Boolean = prefs.getBoolean(KEY_ENABLED, false)

    fun loadConfig(): NativeConfig? {
        val baseUrl = prefs.getString(KEY_BASE_URL, "") ?: ""
        val credential = prefs.getString(KEY_CREDENTIAL, "") ?: ""
        if (baseUrl.isBlank() || credential.isBlank()) return null

        val rule = runCatching {
            JSONObject(prefs.getString(KEY_RULE, "") ?: "{}")
        }.getOrDefault(JSONObject())

        val packages = mutableSetOf<String>()
        rule.optJSONArray("monitored_packages")?.let { array ->
            for (index in 0 until array.length()) {
                val packageName = array.optString(index, "").trim()
                if (packageName.isNotEmpty()) packages.add(packageName)
            }
        }

        val interval = rule.optInt("sample_interval_seconds", 7).coerceIn(5, 10)
        val threshold = when (rule.optString("sensitivity", "standard")) {
            "low" -> 0.60f
            "strict" -> 0.25f
            else -> 0.40f
        }

        return NativeConfig(
            baseUrl = baseUrl,
            credential = credential,
            monitoredPackages = packages,
            sampleIntervalSeconds = interval,
            threshold = threshold,
            monitoringEnabled = rule.optBoolean("monitoring_enabled", true),
            enabled = prefs.getBoolean(KEY_ENABLED, false),
        )
    }

    fun pendingCount(): Int = loadEvents().length()

    fun enqueueEvent(event: JSONObject) {
        val events = loadEvents()
        val eventId = event.optString("event_id", "")
        if (eventId.isNotEmpty()) {
            for (index in events.length() - 1 downTo 0) {
                if (events.optJSONObject(index)?.optString("event_id", "") == eventId) {
                    events.remove(index)
                }
            }
        }
        events.put(event)

        val cutoff = Instant.now().minusSeconds(7 * 24 * 60 * 60L)
        for (index in events.length() - 1 downTo 0) {
            val item = events.optJSONObject(index) ?: continue
            val occurredAt = runCatching {
                Instant.parse(item.optString("occurred_at", ""))
            }.getOrNull()
            if (occurredAt == null || occurredAt.isBefore(cutoff)) {
                events.remove(index)
            }
        }
        while (events.length() > MAX_ENTRIES) {
            events.remove(0)
        }
        saveEvents(events)
    }

    fun loadEvents(): JSONArray {
        val raw = prefs.getString(KEY_EVENTS, "") ?: ""
        if (raw.isBlank()) return JSONArray()
        return runCatching { JSONArray(raw) }.getOrDefault(JSONArray())
    }

    fun saveEvents(events: JSONArray) {
        prefs.edit().putString(KEY_EVENTS, events.toString()).apply()
    }

    fun clearSessionData() {
        prefs.edit()
            .remove(KEY_CREDENTIAL)
            .remove(KEY_RULE)
            .remove(KEY_ENABLED)
            .remove(KEY_EVENTS)
            .apply()
    }

    private companion object {
        const val PREFS_NAME = "guardianlens_native"
        const val KEY_BASE_URL = "base_url"
        const val KEY_CREDENTIAL = "credential"
        const val KEY_RULE = "rule"
        const val KEY_ENABLED = "enabled"
        const val KEY_EVENTS = "events"
        const val MAX_ENTRIES = 200
    }
}
