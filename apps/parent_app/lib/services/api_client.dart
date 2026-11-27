import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';

/// Connectivity snapshot exposed to the UI after each successful or failed
/// network attempt.
class ApiSyncStatus {
  const ApiSyncStatus({this.lastSuccess, this.error});

  final DateTime? lastSuccess;
  final String? error;

  bool get isOffline => error != null;
}

/// Raised when the backend answers with a non-success status or is unreachable.
class ApiException implements Exception {
  ApiException(this.statusCode, this.message);

  /// HTTP status code, or `0` when the request never reached the server.
  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

/// Result of a successful sign-in.
class AuthResult {
  const AuthResult({this.accessToken, this.refreshToken, this.user});

  final String? accessToken;
  final String? refreshToken;
  final Map<String, dynamic>? user;
}

/// Thin JSON client for the GuardianLens backend.
///
/// It owns the JWT pair, adds the `Authorization` header to every request and
/// transparently refreshes an expired access token once.
class ApiClient {
  ApiClient({
    http.Client? client,
    String? baseUrl,
    this.onSessionChanged,
    this.onSyncStatusChanged,
  })  : _client = client ?? http.Client(),
        _baseUrl = _normaliseBaseUrl(baseUrl ?? ApiConfig.baseUrl);

  final http.Client _client;
  final String _baseUrl;

  /// Called whenever the token pair changes, so the caller can persist it.
  final void Function(String? access, String? refresh)? onSessionChanged;

  /// Called on a successful or failed connection attempt, so the UI can show
  /// an honest "last synced" state instead of stale data with no context.
  final void Function(ApiSyncStatus status)? onSyncStatusChanged;

  ApiSyncStatus _syncStatus = const ApiSyncStatus();

  /// Current connectivity snapshot. Read-only for callers.
  ApiSyncStatus get syncStatus => _syncStatus;

  /// Read requests are retried once after a transient failure. Mutations are
  /// not retried automatically to avoid duplicate writes.
  int retryReads = 1;
  Duration retryDelay = const Duration(milliseconds: 250);

  String? _accessToken;
  String? _refreshToken;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;

  set accessToken(String? value) {
    _accessToken = value;
    _notifySession();
  }

  set refreshToken(String? value) {
    _refreshToken = value;
    _notifySession();
  }

  bool get hasSession => (accessToken ?? '').isNotEmpty;

  void _notifySession() => onSessionChanged?.call(_accessToken, _refreshToken);

  static String _normaliseBaseUrl(String value) {
    var base = value.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    return base;
  }

  // ---------------------------------------------------------------------------
  // Authentication
  // ---------------------------------------------------------------------------

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final data = await _send(
      'POST',
      ApiConfig.loginPath,
      body: {
        'username': email.trim().toLowerCase(),
        'password': password,
      },
    );

    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    accessToken = map['access'] as String?;
    refreshToken = map['refresh'] as String?;
    final user = map['user'];
    return AuthResult(
      accessToken: accessToken,
      refreshToken: refreshToken,
      user: user is Map<String, dynamic> ? user : null,
    );
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String password2,
  }) async {
    await _send(
      'POST',
      ApiConfig.registerPath,
      body: {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'password2': password2,
      },
    );
  }

  Future<Map<String, dynamic>> me() async {
    final data = await _send('GET', ApiConfig.mePath);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? email,
    String? phoneNumber,
    bool? pushNotificationsEnabled,
    bool? emailSummaryEnabled,
    String? emailSummaryFrequency,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (email != null) body['email'] = email;
    if (phoneNumber != null) body['phone_number'] = phoneNumber;
    if (pushNotificationsEnabled != null) {
      body['push_notifications_enabled'] = pushNotificationsEnabled;
    }
    if (emailSummaryEnabled != null) {
      body['email_summary_enabled'] = emailSummaryEnabled;
    }
    if (emailSummaryFrequency != null) {
      body['email_summary_frequency'] = emailSummaryFrequency;
    }
    final data = await _send('PATCH', ApiConfig.mePath, body: body);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _send(
      'POST',
      ApiConfig.changePasswordPath,
      body: {'old_password': oldPassword, 'new_password': newPassword},
    );
  }

  /// Sends a one-time reset code to the account's email address.
  Future<void> requestPasswordReset(String email) async {
    await _send(
      'POST',
      ApiConfig.passwordResetPath,
      body: {'email': email.trim().toLowerCase()},
    );
  }

  /// Exchanges the emailed code for a new password.
  Future<void> confirmPasswordReset({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    await _send(
      'POST',
      ApiConfig.passwordResetConfirmPath,
      body: {
        'email': email.trim().toLowerCase(),
        'token': token.trim(),
        'new_password': newPassword,
      },
    );
  }

  /// Permanently deletes the signed-in parent's account.
  Future<void> deleteAccount(String password) async {
    await _send(
      'POST',
      ApiConfig.deleteAccountPath,
      body: {'password': password},
    );
    clearSession();
  }

  void clearSession() {
    _accessToken = null;
    _refreshToken = null;
    _notifySession();
  }

  // ---------------------------------------------------------------------------
  // Devices and pairing
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> fetchDevices() {
    return _list(ApiConfig.devicesPath);
  }

  /// Pauses or resumes monitoring on every device in the family.
  Future<List<Map<String, dynamic>>> setMonitoringEnabled(bool enabled) async {
    final data = await _send(
      'POST',
      ApiConfig.deviceMonitoringPath,
      body: {'enabled': enabled},
    );
    if (data is Map && data['devices'] is List) {
      return (data['devices'] as List)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
    }
    return <Map<String, dynamic>>[];
  }

  Future<Map<String, dynamic>> revokeDevice(int id) async {
    final data = await _send('POST', ApiConfig.deviceRevokePath(id));
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> issuePairingCode() async {
    final data = await _send('POST', ApiConfig.pairingCodesPath);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  // ---------------------------------------------------------------------------
  // Monitoring
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> fetchRule(int deviceId) async {
    final data = await _send('GET', ApiConfig.deviceRulePath(deviceId));
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateRule(
    int deviceId, {
    String? sensitivity,
    int? sampleIntervalSeconds,
    List<String>? monitoredPackages,
    Map<String, Map<String, dynamic>>? appControls,
  }) async {
    final body = <String, dynamic>{};
    if (sensitivity != null) body['sensitivity'] = sensitivity;
    if (sampleIntervalSeconds != null) {
      body['sample_interval_seconds'] = sampleIntervalSeconds;
    }
    if (monitoredPackages != null) {
      body['monitored_packages'] = monitoredPackages;
    }
    if (appControls != null) {
      body['app_controls'] = appControls;
    }
    final data = await _send(
      'PATCH',
      ApiConfig.deviceRulePath(deviceId),
      body: body,
    );
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  // ---------------------------------------------------------------------------
  // Alerts and events
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> fetchAlerts({String? status}) {
    return _list(
      ApiConfig.alertsPath,
      query: status == null ? null : {'status': status},
    );
  }

  /// Marks one alert as `resolved` (the only status a parent may set).
  Future<Map<String, dynamic>> resolveAlert(int id) async {
    final data = await _send(
      'PATCH',
      ApiConfig.alertPath(id),
      body: {'status': 'resolved'},
    );
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> fetchEvents({
    String? category,
    String? riskLevel,
    int? device,
  }) {
    final query = <String, String>{};
    if (category != null && category.isNotEmpty) query['category'] = category;
    if (riskLevel != null && riskLevel.isNotEmpty) query['risk_level'] = riskLevel;
    if (device != null) query['device'] = '$device';
    return _list(ApiConfig.eventsPath, query: query.isEmpty ? null : query);
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  /// Fetches every page so lists never silently stop at the backend's 25-item
  /// page size. The backend supplies absolute `next` URLs; we keep only the
  /// path/query so the configured base URL is always used.
  Future<List<Map<String, dynamic>>> _list(
    String path, {
    Map<String, String>? query,
  }) async {
    final items = <Map<String, dynamic>>[];
    var nextPath = path;
    var nextQuery = query;

    for (var page = 0; page < 20; page++) {
      final data = await _send('GET', nextPath, query: nextQuery);
      if (data is List) {
        items.addAll(data.whereType<Map<String, dynamic>>());
        break;
      }
      if (data is Map && data['results'] is List) {
        items.addAll((data['results'] as List).whereType<Map<String, dynamic>>());
      }
      final next = data is Map ? data['next'] : null;
      if (next is! String || next.isEmpty) break;
      final uri = Uri.parse(next);
      nextPath = uri.path;
      nextQuery = uri.queryParameters.isEmpty ? null : uri.queryParameters;
    }
    return items;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$_baseUrl$path');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(
      queryParameters: <String, String>{
        ...uri.queryParameters,
        ...query,
      },
    );
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool allowRefresh = true,
    int? retriesRemaining,
  }) async {
    final uri = _uri(path, query);
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (hasSession) headers['Authorization'] = 'Bearer $accessToken';

    final attemptsLeft =
        retriesRemaining ?? (method == 'GET' ? retryReads : 0);

    late http.Response response;
    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _client.send(request);
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      if (attemptsLeft > 0) {
        await Future<void>.delayed(retryDelay);
        return _send(
          method,
          path,
          query: query,
          body: body,
          allowRefresh: allowRefresh,
          retriesRemaining: attemptsLeft - 1,
        );
      }
      const message = 'Could not reach the server. Check your connection.';
      _reportSyncFailure(message);
      throw ApiException(0, message);
    }

    final decoded = _decode(response);
    if (response.statusCode >= 500 && attemptsLeft > 0) {
      await Future<void>.delayed(retryDelay);
      return _send(
        method,
        path,
        query: query,
        body: body,
        allowRefresh: allowRefresh,
        retriesRemaining: attemptsLeft - 1,
      );
    }

    if (response.statusCode == 401 &&
        allowRefresh &&
        (refreshToken ?? '').isNotEmpty) {
      final refreshed = await _refresh();
      if (refreshed) {
        return _send(
          method,
          path,
          query: query,
          body: body,
          allowRefresh: false,
        );
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      _reportSyncSuccess();
      return decoded;
    }

    final message = _errorMessage(response, decoded);
    if (response.statusCode == 0 || response.statusCode >= 500) {
      _reportSyncFailure(message);
    }
    throw ApiException(response.statusCode, message);
  }

  void _reportSyncSuccess() {
    _syncStatus = ApiSyncStatus(lastSuccess: DateTime.now());
    onSyncStatusChanged?.call(_syncStatus);
  }

  void _reportSyncFailure(String message) {
    _syncStatus = ApiSyncStatus(
      lastSuccess: _syncStatus.lastSuccess,
      error: message,
    );
    onSyncStatusChanged?.call(_syncStatus);
  }

  Future<bool> _refresh() async {
    final token = refreshToken;
    if (token == null || token.isEmpty) return false;
    try {
      final data = await _send(
        'POST',
        ApiConfig.refreshPath,
        body: {'refresh': token},
        allowRefresh: false,
      );
      if (data is Map && data['access'] is String) {
        accessToken = data['access'] as String;
        final rotated = data['refresh'];
        if (rotated is String && rotated.isNotEmpty) refreshToken = rotated;
        return true;
      }
    } catch (_) {
      // Fall through and clear the stale session.
    }
    clearSession();
    return false;
  }

  dynamic _decode(http.Response response) {
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      return response.body;
    }
  }

  String _errorMessage(http.Response response, dynamic decoded) {
    if (decoded is Map) {
      final detail = decoded['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      for (final value in decoded.values) {
        if (value is List && value.isNotEmpty) return value.first.toString();
        if (value is String && value.isNotEmpty) return value;
        if (value is Map && value.isNotEmpty) {
          final nested = _errorMessage(response, value);
          if (!nested.startsWith('Something went wrong')) return nested;
        }
      }
    }
    if (response.statusCode == 401) return 'Incorrect email or password.';
    if (response.statusCode == 403) {
      return 'You do not have access to this resource.';
    }
    if (response.statusCode == 404) {
      return 'This resource is no longer available.';
    }
    return 'Something went wrong (${response.statusCode}). Please try again.';
  }
}
