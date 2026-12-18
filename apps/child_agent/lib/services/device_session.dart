import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

/// The paired-device credential kept on disk between launches.
class DeviceSession {
  const DeviceSession({
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    required this.credential,
  });

  final int deviceId;
  final String deviceName;
  final String platform;

  /// `<id>.<secret>` sent as `Authorization: Device <credential>`.
  final String credential;

  bool get isPaired => credential.isNotEmpty;

  static const String _deviceIdKey = 'guardianlens.device.id';
  static const String _deviceNameKey = 'guardianlens.device.name';
  static const String _platformKey = 'guardianlens.device.platform';
  static const String _credentialKey = 'guardianlens.device.credential';

  factory DeviceSession.fromPairedDevice(PairedDevice device) {
    return DeviceSession(
      deviceId: device.id,
      deviceName: device.name,
      platform: device.platform,
      credential: device.credential,
    );
  }

  /// Returns the stored session, or `null` when this device is not paired.
  static Future<DeviceSession?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final credential = (prefs.getString(_credentialKey) ?? '').trim();
    if (credential.isEmpty) return null;

    return DeviceSession(
      deviceId: prefs.getInt(_deviceIdKey) ?? 0,
      deviceName: prefs.getString(_deviceNameKey) ?? 'This device',
      platform: prefs.getString(_platformKey) ?? 'android',
      credential: credential,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_deviceIdKey, deviceId);
    await prefs.setString(_deviceNameKey, deviceName);
    await prefs.setString(_platformKey, platform);
    await prefs.setString(_credentialKey, credential);
  }

  Future<void> clear() => clearStored();

  /// Removes any paired-device session saved on this installation.
  static Future<void> clearStored() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_deviceIdKey);
    await prefs.remove(_deviceNameKey);
    await prefs.remove(_platformKey);
    await prefs.remove(_credentialKey);
  }
}
