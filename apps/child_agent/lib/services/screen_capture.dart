import 'package:flutter/services.dart';

/// Dart bridge to the native Android MediaProjection capture plugin
/// (see `MainActivity.kt` and `ScreenCaptureService.kt`).
///
/// Android only; calls are no-ops that throw [MissingPluginException] elsewhere.
class ScreenCapture {
  const ScreenCapture();

  static const MethodChannel _channel = MethodChannel('guardianlens/capture');

  /// Shows the system screen-capture consent dialog. Returns true if granted.
  Future<bool> requestPermission() async {
    final granted = await _channel.invokeMethod<bool>('requestPermission');
    return granted ?? false;
  }

  /// True while the native capture service is active.
  Future<bool> isRunning() async {
    final running = await _channel.invokeMethod<bool>('isRunning');
    return running ?? false;
  }

  /// Returns the latest screen frame as JPEG bytes, or null if unavailable.
  Future<Uint8List?> captureJpeg() {
    return _channel.invokeMethod<Uint8List>('capture');
  }

  /// Package id of the app currently on screen, when Usage access was granted.
  /// Returns `null` on unsupported platforms or without that permission.
  Future<String?> foregroundPackage() async {
    try {
      return await _channel.invokeMethod<String>('foregroundPackage');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// True when Usage access is granted (needed for per-app limits).
  Future<bool> hasUsageAccess() async {
    try {
      return await _channel.invokeMethod<bool>('hasUsageAccess') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens Android's Usage access settings so per-app limits can be precise.
  Future<void> openUsageAccess() async {
    try {
      await _channel.invokeMethod<void>('openUsageAccess');
    } on MissingPluginException {
      // Desktop previews have no usage settings; nothing to do.
    }
  }

  /// Stops the native MediaProjection capture service.
  Future<void> stop() => _channel.invokeMethod<void>('stop');

  /// Stores the credential/rule the native accessibility monitor needs when
  /// Flutter is not running. [enabled] is false when the parent pauses
  /// monitoring or an app schedule blocks it.
  Future<void> configureMonitor({
    required String baseUrl,
    required String credential,
    required String ruleJson,
    required bool enabled,
  }) async {
    try {
      await _channel.invokeMethod<void>('configureMonitor', <String, dynamic>{
        'baseUrl': baseUrl,
        'credential': credential,
        'ruleJson': ruleJson,
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Desktop previews do not have a native monitor.
    }
  }

  /// Turns background monitoring on/off without changing the parent's rule.
  Future<void> setMonitorEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setMonitorEnabled', <String, dynamic>{
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Desktop previews do not have a native monitor.
    }
  }

  /// Whether the child has left background monitoring turned on.
  Future<bool> isMonitorEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isMonitorEnabled') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// True while the system-bound accessibility monitor is connected.
  Future<bool> isNativeMonitorRunning() async {
    try {
      return await _channel.invokeMethod<bool>('isNativeMonitorRunning') ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  /// True only after the child enables GuardianLens in Accessibility settings.
  Future<bool> isAccessibilityEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isAccessibilityEnabled') ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens the Android Accessibility settings page for explicit opt-in.
  Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod<void>('openAccessibilitySettings');
    } on MissingPluginException {
      // Desktop previews have no Android settings.
    }
  }

  /// True when GuardianLens is active as an Android device administrator.
  Future<bool> isDeviceAdminActive() async {
    try {
      return await _channel.invokeMethod<bool>('isDeviceAdminActive') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens Android's device-admin activation prompt. Returns true when active.
  Future<bool> activateDeviceAdmin() async {
    try {
      return await _channel.invokeMethod<bool>('activateDeviceAdmin') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// True when Android reports the app is blocked from uninstalling.
  Future<bool> isUninstallBlocked() async {
    try {
      return await _channel.invokeMethod<bool>('isUninstallBlocked') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Attempts to block uninstall. Succeeds directly only for Device Owner;
  /// active device-admin mode still requires deactivation in Settings.
  Future<bool> setUninstallBlocked(bool blocked) async {
    try {
      return await _channel.invokeMethod<bool>(
            'setUninstallBlocked',
            <String, dynamic>{'blocked': blocked},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Number of derived events waiting for the backend in native storage.
  Future<int> nativePendingCount() async {
    try {
      return await _channel.invokeMethod<int>('nativePendingCount') ?? 0;
    } on MissingPluginException {
      return 0;
    }
  }

  /// Clears native credentials, rule, and queued events after unpairing.
  Future<void> clearMonitorData() async {
    try {
      await _channel.invokeMethod<void>('clearMonitorData');
    } on MissingPluginException {
      // Desktop previews do not have a native monitor.
    }
  }

  /// Shared per-day app usage tracked by the native background monitor.
  /// Returns null when the native store is unavailable so callers can fall
  /// back to their local storage.
  Future<String?> loadUsageRaw() async {
    try {
      return await _channel.invokeMethod<String>('loadAppUsage');
    } catch (_) {
      return null;
    }
  }

  /// Persists the shared usage record in the native store. Returns false when
  /// the native store is unavailable.
  Future<bool> saveUsageRaw(String raw) async {
    try {
      await _channel.invokeMethod<void>('saveAppUsage', <String, dynamic>{
        'raw': raw,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> clearUsageRaw() async {
    try {
      await _channel.invokeMethod<void>('clearAppUsage');
      return true;
    } catch (_) {
      return false;
    }
  }
}
