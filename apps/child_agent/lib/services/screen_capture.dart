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

  /// Opens Android's Usage access settings so per-app limits can be precise.
  Future<void> openUsageAccess() async {
    try {
      await _channel.invokeMethod<void>('openUsageAccess');
    } on MissingPluginException {
      // Desktop previews have no usage settings; nothing to do.
    }
  }

  /// Stops the native capture service.
  Future<void> stop() => _channel.invokeMethod<void>('stop');
}
