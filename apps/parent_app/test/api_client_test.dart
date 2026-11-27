import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:parent_app/models.dart';
import 'package:parent_app/services/api_client.dart';

void main() {
  test('login stores the JWT pair and returns the user', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'access': 'access-token',
          'refresh': 'refresh-token',
          'user': {'id': 1, 'name': 'Joshua', 'email': 'joshua@example.com'},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local');

    final result =
        await api.login(email: 'Joshua@Example.com', password: 'secret123');

    expect(api.accessToken, 'access-token');
    expect(api.refreshToken, 'refresh-token');
    expect(result.user?['name'], 'Joshua');
    expect(captured.url.path, '/api/auth/login/');
    expect(jsonDecode(captured.body)['username'], 'joshua@example.com');
  });

  test('login reports the new tokens to the session listener', () async {
    final mock = MockClient((request) async {
      return http.Response(
        jsonEncode({'access': 'a1', 'refresh': 'r1'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    String? notifiedAccess;
    String? notifiedRefresh;
    final api = ApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      onSessionChanged: (access, refresh) {
        notifiedAccess = access;
        notifiedRefresh = refresh;
      },
    );

    await api.login(email: 'joshua@example.com', password: 'secret123');

    expect(notifiedAccess, 'a1');
    expect(notifiedRefresh, 'r1');
  });

  test('resolveAlert PATCHes the resolved status', () async {
    late http.Request captured;    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({'id': 7, 'status': 'resolved'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local')
      ..accessToken = 'access';

    await api.resolveAlert(7);

    expect(captured.method, 'PATCH');
    expect(captured.url.path, '/api/alerts/7/');
    expect(captured.headers['Authorization'], 'Bearer access');
    expect(jsonDecode(captured.body)['status'], 'resolved');
  });

  test('fetchDevices unwraps pagination and maps device fields', () async {
    final mock = MockClient((request) async {
      expect(request.url.path, '/api/devices/');
      expect(request.headers['Authorization'], 'Bearer access');
      return http.Response(
        jsonEncode({
          'count': 1,
          'next': null,
          'previous': null,
          'results': [
            {
              'id': 7,
              'name': 'Alex phone',
              'platform': 'android',
              'monitoring_enabled': true,
              'is_revoked': false,
              'paired_at': '2026-11-18T10:00:00Z',
              'last_seen_at': '2026-11-18T10:05:00Z',
              'rule_version': 3,
              'rule_acknowledged_version': 2,
            },
          ],
        }),
        200,
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local')
      ..accessToken = 'access';

    final devices =
        (await api.fetchDevices()).map(DeviceItem.fromJson).toList();

    expect(devices, hasLength(1));
    expect(devices.single.id, 7);
    expect(devices.single.name, 'Alex phone');
    expect(devices.single.monitoringEnabled, isTrue);
    expect(devices.single.ruleSynced, isFalse);
  });

  test('alertItemFromApi maps category and risk onto the UI model', () {
    final item = alertItemFromApi({
      'id': 3,
      'device_name': 'Alex phone',
      'category': 'sexual',
      'risk_level': 'high',
      'decision_reason': 'visual',
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
    });

    expect(item.id, '3');
    expect(item.app, 'Alex phone');
    expect(item.title, 'Adult Content Detected');
    expect(item.severity, Severity.high);
  });

  test('historyEntryFromApi keeps the alert link', () {
    final entry = historyEntryFromApi({
      'event_id': 'uuid-1',
      'device_name': 'Alex phone',
      'category': 'violence',
      'risk_level': 'high',
      'decision_reason': 'combined',
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
      'alert_id': 9,
    });

    expect(entry.id, 'uuid-1');
    expect(entry.category, HistoryCategory.alert);
    expect(entry.alertId, '9');
  });

  test('appsFromRule reflects the backend packages', () {
    final rule = MonitoringRuleModel.fromJson({
      'sensitivity': 'strict',
      'sample_interval_seconds': 5,
      'monitored_packages': ['com.google.android.youtube', 'com.example.custom'],
      'version': 4,
      'acknowledged_version': 4,
      'needs_acknowledgement': false,
    });

    final apps = appsFromRule(rule);
    final youtube = apps.firstWhere((app) => app.name == 'YouTube');
    final discord = apps.firstWhere((app) => app.name == 'Discord');
    final custom = apps.firstWhere((app) => app.packageId == 'com.example.custom');

    expect(rule.sensitivity, Sensitivity.strict);
    expect(youtube.enabled, isTrue);
    expect(discord.enabled, isFalse);
    expect(custom.enabled, isTrue);
    expect(custom.name, 'Custom');
    expect(packagesFromApps(apps), containsAll(<String>[
      'com.google.android.youtube',
      'com.example.custom',
    ]));
    expect(packagesFromApps(apps), isNot(contains('com.discord')));
  });

  test('refreshes an expired access token and retries once', () async {
    var calls = 0;
    final mock = MockClient((request) async {
      calls++;
      if (request.url.path == '/api/auth/token/refresh/') {
        return http.Response(jsonEncode({'access': 'fresh'}), 200);
      }
      if (request.headers['Authorization'] == 'Bearer fresh') {
        return http.Response(jsonEncode({'results': <dynamic>[]}), 200);
      }
      return http.Response('{"detail":"expired"}', 401);
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local')
      ..accessToken = 'stale'
      ..refreshToken = 'refresh';

    final devices = await api.fetchDevices();

    expect(devices, isEmpty);
    expect(api.accessToken, 'fresh');
    expect(calls, 3);
  });

  test('surfaces backend validation messages', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({'password': 'Password must be at least 8 characters.'}),
        400,
      ),
    );
    final api = ApiClient(client: mock, baseUrl: 'http://test.local');

    await expectLater(
      api.register(
        name: 'A',
        email: 'a@example.com',
        password: 'x',
        password2: 'x',
      ),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Password must be at least 8 characters.',
        ),
      ),
    );
  });
}
