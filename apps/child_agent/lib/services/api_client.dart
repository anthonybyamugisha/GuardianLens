import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/device_profile.dart';
import '../models/monitoring_rule.dart';

/// Raised when the backend answers with a non-success status or is unreachable.
class ApiException implements Exception {
  ApiException(this.statusCode, this.message);

  /// HTTP status code, or `0` when the request never reached the server.
  final int statusCode;
  final String message;

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

/// The result of redeeming a pairing code.
class PairedDevice {
  const PairedDevice({
    required this.id,
    required this.name,
    required this.platform,
    required this.credential,
  });

  final int id;
  final String name;
  final String platform;

  /// The `Device` auth credential (`<id>.<secret>`), shown only once.
  final String credential;
}

/// JSON client for the child half of the GuardianLens API.
///
/// Every authenticated call sends `Authorization: Device <credential>`.
class ChildApiClient {
  ChildApiClient({http.Client? client, String? baseUrl, this.credential})
      : _client = client ?? http.Client(),
        _baseUrl = _normaliseBaseUrl(baseUrl ?? ApiConfig.baseUrl);

  final http.Client _client;
  final String _baseUrl;

  /// Device credential for this installation, if it is already paired.
  String? credential;

  bool get hasCredential => (credential ?? '').isNotEmpty;

  static String _normaliseBaseUrl(String value) {
    var base = value.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    return base;
  }

  // ---------------------------------------------------------------------------
  // Pairing
  // ---------------------------------------------------------------------------

  Future<PairedDevice> redeemPairingCode({
    required String code,
    required String name,
    String platform = 'android',
  }) async {
    final data = await _send(
      'POST',
      ApiConfig.redeemPairingCodePath,
      body: {'code': code.trim(), 'name': name.trim(), 'platform': platform},
    );
    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    final device = map['device'];
    final deviceMap =
        device is Map<String, dynamic> ? device : const <String, dynamic>{};
    final credential = (map['credential'] as String?)?.trim() ?? '';

    if (credential.isEmpty) {
      throw ApiException(0, 'The server did not return a device credential.');
    }

    return PairedDevice(
      id: _asInt(deviceMap['id']) ?? 0,
      name: (deviceMap['name'] as String?)?.trim() ?? name.trim(),
      platform: (deviceMap['platform'] as String?) ?? platform,
      credential: credential,
    );
  }

  // ---------------------------------------------------------------------------
  // Device profile and heartbeat
  // ---------------------------------------------------------------------------

  /// Returns this device's own record from the backend.
  Future<DeviceProfile> fetchProfile() async {
    final data = await _send('GET', ApiConfig.deviceProfilePath);
    return DeviceProfile.fromJson(
      data is Map<String, dynamic> ? data : const <String, dynamic>{},
    );
  }

  /// Tells the backend this paired device is still alive.
  Future<void> sendHeartbeat() async {
    await _send(
      'POST',
      ApiConfig.deviceHeartbeatPath,
      body: <String, dynamic>{'status': 'active'},
    );
  }

  // ---------------------------------------------------------------------------
  // Monitoring rule
  // ---------------------------------------------------------------------------

  Future<MonitoringRule> fetchRule() async {
    final data = await _send('GET', ApiConfig.deviceRulePath);
    return MonitoringRule.fromJson(
      data is Map<String, dynamic> ? data : const <String, dynamic>{},
    );
  }

  Future<MonitoringRule> acknowledgeRule(int version) async {
    final data = await _send(
      'POST',
      ApiConfig.deviceRuleAckPath,
      body: {'version': version},
    );
    return MonitoringRule.fromJson(
      data is Map<String, dynamic> ? data : const <String, dynamic>{},
    );
  }

  // ---------------------------------------------------------------------------
  // Events
  // ---------------------------------------------------------------------------

  /// Uploads one moderation decision. The backend de-duplicates by `eventId`.
  Future<void> submitEvent({
    required String eventId,
    required String category,
    required String riskLevel,
    required String decisionReason,
    required double probability,
    required double threshold,
    required bool warningShown,
    Map<String, dynamic> details = const <String, dynamic>{},
    DateTime? occurredAt,
  }) async {
    await submitEventBody(<String, dynamic>{
      'event_id': eventId,
      'occurred_at': (occurredAt ?? DateTime.now()).toUtc().toIso8601String(),
      'category': category,
      'risk_level': riskLevel,
      'probability': probability,
      'threshold': threshold,
      'decision_reason': decisionReason,
      'warning_shown': warningShown,
      'details': details,
    });
  }

  /// Uploads a body built by the offline queue.
  Future<void> submitEventBody(Map<String, dynamic> body) async {
    await _send('POST', ApiConfig.eventsPath, body: body);
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    final credential = this.credential;
    if ((credential ?? '').isNotEmpty) {
      headers['Authorization'] = 'Device $credential';
    }

    late http.Response response;
    try {
      final request = http.Request(method, _uri(path))..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _client.send(request);
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      throw ApiException(
        0,
        'Could not reach the server. Check your connection.',
      );
    }

    final decoded = _decode(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }
    throw ApiException(
      response.statusCode,
      _errorMessage(response, decoded),
    );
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
    if (response.statusCode == 401 || response.statusCode == 403) {
      return 'This device is no longer linked. Ask your parent for a new code.';
    }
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
    if (response.statusCode == 404) {
      return 'The server could not find that request.';
    }
    return 'Something went wrong (${response.statusCode}). Please try again.';
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
