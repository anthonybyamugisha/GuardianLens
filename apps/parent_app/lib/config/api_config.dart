class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  // Authentication
  static const String loginPath = '/api/auth/login/';
  static const String registerPath = '/api/auth/register/';
  static const String refreshPath = '/api/auth/token/refresh/';
  static const String mePath = '/api/auth/me/';
  static const String changePasswordPath = '/api/auth/change-password/';
  static const String passwordResetPath = '/api/auth/password-reset/';
  static const String passwordResetConfirmPath = '/api/auth/password-reset/confirm/';
  static const String deleteAccountPath = '/api/auth/delete-account/';

  // Devices and pairing
  static const String devicesPath = '/api/devices/';
  static const String deviceMonitoringPath = '/api/devices/monitoring/';
  static const String pairingCodesPath = '/api/pairing/codes/';

  // Monitoring
  static const String eventsPath = '/api/events/';
  static const String alertsPath = '/api/alerts/';

  static String devicePath(int id) => '$devicesPath$id/';

  static String deviceRevokePath(int id) => '${devicePath(id)}revoke/';

  static String deviceRulePath(int id) => '${devicePath(id)}rule/';

  static String alertPath(int id) => '$alertsPath$id/';
}
