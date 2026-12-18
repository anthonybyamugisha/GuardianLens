package com.guardianlens.child_agent

import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/// Raised when the backend no longer accepts this device's credential.
class UnauthorizedException(message: String) : IOException(message)

/// Small authenticated HTTP client used by the native monitor when Flutter is
/// not running. It talks only to the GuardianLens backend configured by the app.
class NativeMonitorApi {

    fun sendHeartbeat(config: NativeConfig) {
        post(config, "/api/device/heartbeat/", JSONObject().put("status", "active").toString())
    }

    fun submitEvent(config: NativeConfig, event: JSONObject) {
        post(config, "/api/events/", event.toString())
    }

    fun fetchRule(config: NativeConfig): JSONObject {
        val response = request(
            config = config,
            path = "/api/device/rule/",
            method = "GET",
            body = null,
        ) ?: return JSONObject()
        return runCatching { JSONObject(response) }.getOrDefault(JSONObject())
    }

    fun acknowledgeRule(config: NativeConfig, version: Int) {
        post(
            config,
            "/api/device/rule/ack/",
            JSONObject().put("version", version).toString(),
        )
    }

    private fun post(config: NativeConfig, path: String, body: String) {
        request(config, path, "POST", body)
    }

    private fun request(
        config: NativeConfig,
        path: String,
        method: String,
        body: String?,
    ): String? {
        val base = config.baseUrl.trim().trimEnd('/')
        val connection = URL("$base$path").openConnection() as HttpURLConnection
        connection.requestMethod = method
        connection.connectTimeout = 5_000
        connection.readTimeout = 10_000
        connection.setRequestProperty("Accept", "application/json")
        connection.setRequestProperty(
            "Authorization",
            "Device ${config.credential}",
        )
        if (body != null) {
            connection.setRequestProperty("Content-Type", "application/json")
            connection.doOutput = true
        }

        try {
            if (body != null) {
                connection.outputStream.use { stream ->
                    stream.write(body.toByteArray(Charsets.UTF_8))
                    stream.flush()
                }
            }
            val code = connection.responseCode
            if (code == 401 || code == 403) {
                throw UnauthorizedException(
                    "GuardianLens API rejected the device credential (HTTP $code)",
                )
            }
            if (code !in 200..299) {
                throw IOException("GuardianLens API returned HTTP $code")
            }
            return connection.inputStream?.bufferedReader()?.use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }
}
