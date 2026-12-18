package com.guardianlens.child_agent

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.temporal.ChronoUnit

/// Allowed window and daily budget for one monitored app.
data class NativeAppControl(
    val startMinute: Int?,
    val endMinute: Int?,
    val dailyLimitMinutes: Int?,
)

/// Minimal configuration and offline event storage for the native monitor.
///
/// Only metadata is persisted. Frames and OCR text are never written here.
data class NativeConfig(
    val baseUrl: String,
    val credential: String,
    val monitoredPackages: Set<String>,
    val appControls: Map<String, NativeAppControl>,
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

        val appControls = mutableMapOf<String, NativeAppControl>()
        rule.optJSONObject("app_controls")?.let { controls ->
            val keys = controls.keys()
            while (keys.hasNext()) {
                val packageName = keys.next()
                val item = controls.optJSONObject(packageName) ?: continue
                val start = optionalInt(item, "start_minute")
                val end = optionalInt(item, "end_minute")
                val limit = optionalInt(item, "daily_limit_minutes")
                if ((start != null && end != null) || limit != null) {
                    appControls[packageName] = NativeAppControl(start, end, limit)
                }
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
            appControls = appControls,
            sampleIntervalSeconds = interval,
            threshold = threshold,
            monitoringEnabled = rule.optBoolean("monitoring_enabled", true),
            enabled = prefs.getBoolean(KEY_ENABLED, false),
        )
    }

    private fun optionalInt(obj: JSONObject, key: String): Int? {
        if (!obj.has(key) || obj.isNull(key)) return null
        return obj.optInt(key)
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

    /// Shared `day|package=seconds;...` usage string, also read and written by
    /// the Flutter app controls gate so background and foreground usage match.
    fun loadUsageRaw(): String = prefs.getString(KEY_USAGE, "") ?: ""

    fun saveUsageRaw(raw: String) {
        prefs.edit().putString(KEY_USAGE, raw).apply()
    }

    fun usageSeconds(day: String, packageName: String): Long {
        val prefix = "$day|$packageName="
        for (entry in loadUsageRaw().split(';')) {
            if (entry.startsWith(prefix)) {
                return entry.substring(prefix.length).toLongOrNull() ?: 0L
            }
        }
        return 0L
    }

    fun addUsage(day: String, packageName: String, seconds: Long) {
        if (seconds <= 0) return
        val entries = linkedMapOf<String, Long>()
        for (entry in loadUsageRaw().split(';')) {
            if (entry.isEmpty()) continue
            val sep = entry.indexOf('=')
            if (sep <= 0) continue
            val key = entry.substring(0, sep)
            val value = entry.substring(sep + 1).toLongOrNull() ?: continue
            if (value > 0) entries[key] = value
        }
        val key = "$day|$packageName"
        entries[key] = (entries[key] ?: 0L) + seconds

        val today = runCatching { LocalDate.parse(day) }.getOrNull()
        if (today != null) {
            val stale = entries.keys.filter { entry ->
                val entryDay = entry.substringBefore('|')
                val parsed = runCatching { LocalDate.parse(entryDay) }.getOrNull()
                parsed == null || ChronoUnit.DAYS.between(parsed, today) > 7
            }
            stale.forEach { entries.remove(it) }
        }
        saveUsageRaw(entries.entries.joinToString(";") { "${it.key}=${it.value}" })
    }

    fun clearSessionData() {
        prefs.edit()
            .remove(KEY_BASE_URL)
            .remove(KEY_CREDENTIAL)
            .remove(KEY_RULE)
            .remove(KEY_ENABLED)
            .remove(KEY_EVENTS)
            .remove(KEY_USAGE)
            .apply()
    }

    private companion object {
        const val PREFS_NAME = "guardianlens_native"
        const val KEY_BASE_URL = "base_url"
        const val KEY_CREDENTIAL = "credential"
        const val KEY_RULE = "rule"
        const val KEY_ENABLED = "enabled"
        const val KEY_EVENTS = "events"
        const val KEY_USAGE = "usage"
        const val MAX_ENTRIES = 200
    }
}
