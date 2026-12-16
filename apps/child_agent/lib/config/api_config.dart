/// Backend endpoints used by the child agent.
class ApiConfig {
  ApiConfig._();

  /// The child app normally runs on an Android device/emulator.
  ///
  /// 10.0.2.2 is the host machine from the Android emulator. Point at a LAN
  /// address for a physical phone:
  ///
  ///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static const String redeemPairingCodePath = '/api/pairing/redeem/';
  static const String deviceRulePath = '/api/device/rule/';
  static const String deviceRuleAckPath = '/api/device/rule/ack/';
  static const String eventsPath = '/api/events/';
}
