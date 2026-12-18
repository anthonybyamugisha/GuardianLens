import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:parent_app/models.dart';
import 'package:parent_app/services/api_client.dart';
import 'package:parent_app/theme.dart';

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

  test('alertItemFromApi labels monitoring-stopped alerts clearly', () {
    final item = alertItemFromApi({
      'id': 4,
      'device_name': 'Alex phone',
      'category': 'other',
      'risk_level': 'high',
      'decision_reason': 'manual',
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
      'details': {'kind': 'monitoring_stopped'},
    });

    expect(item.isMonitoringStopped, isTrue);
    expect(item.title, 'Monitoring Stopped');
    expect(item.detail, contains('stopped sending check-ins'));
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

  test('app controls survive a rule round trip and reach the payload', () async {
    final rule = MonitoringRuleModel.fromJson({
      'sensitivity': 'standard',
      'sample_interval_seconds': 7,
      'monitored_packages': ['com.google.android.youtube'],
      'app_controls': {
        'com.google.android.youtube': {
          'start_minute': 16 * 60,
          'end_minute': 20 * 60,
          'daily_limit_minutes': 90,
        },
      },
      'control_explanations': [
        'com.google.android.youtube: checks this app from 4:00 PM to 8:00 PM.',
      ],
      'version': 2,
      'acknowledged_version': 2,
      'needs_acknowledgement': false,
    });
    final apps = appsFromRule(rule);
    final youtube = apps.firstWhere((app) => app.name == 'YouTube');

    expect(youtube.control.summary, '4:00 PM–8:00 PM · 1h 30m/day');
    expect(rule.controlExplanations, hasLength(1));
    expect(appControlsFromApps(apps), {
      'com.google.android.youtube': {
        'start_minute': 960,
        'end_minute': 1200,
        'daily_limit_minutes': 90,
      },
    });

    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({'version': 3}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local');
    await api.updateRule(
      4,
      sensitivity: 'standard',
      monitoredPackages: ['com.google.android.youtube'],
      appControls: appControlsFromApps(apps),
    );

    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    expect(captured.method, 'PATCH');
    expect(body['app_controls'], isA<Map<String, dynamic>>());
    expect(
      (body['app_controls'] as Map<String, dynamic>)['com.google.android.youtube'],
      {'start_minute': 960, 'end_minute': 1200, 'daily_limit_minutes': 90},
    );
  });

  test('app controls skip disabled and unrestricted apps', () {
    const restricted = MonitoredApp(
      name: 'YouTube',
      description: 'Videos',
      enabled: true,
      sensitivity: Sensitivity.balanced,
      accentColor: AppColors.primaryBlue,
      icon: Icons.play_arrow,
      packageId: 'com.youtube',
      control: AppControl(dailyLimitMinutes: 30),
    );
    final controls = appControlsFromApps([
      restricted,
      restricted.copyWith(enabled: false),
      restricted.copyWith(control: const AppControl()),
    ]);

    expect(controls, {'com.youtube': {'daily_limit_minutes': 30}});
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

  test('retries a transient read failure and records the successful sync',
      () async {
    var calls = 0;
    final mock = MockClient((request) async {
      calls++;
      if (calls == 1) throw Exception('offline');
      return http.Response(
        jsonEncode({'count': 0, 'next': null, 'results': <dynamic>[]}),
        200,
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local')
      ..accessToken = 'access'
      ..retryDelay = Duration.zero;

    final devices = await api.fetchDevices();

    expect(devices, isEmpty);
    expect(calls, 2);
    expect(api.syncStatus.isOffline, isFalse);
    expect(api.syncStatus.lastSuccess, isNotNull);
  });

  test('reports offline status but keeps the last successful sync time',
      () async {
    var online = true;
    final mock = MockClient((request) async {
      if (!online) throw Exception('offline');
      return http.Response(
        jsonEncode({'count': 0, 'next': null, 'results': <dynamic>[]}),
        200,
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local')
      ..accessToken = 'access'
      ..retryDelay = Duration.zero;
    await api.fetchDevices();
    final lastSuccess = api.syncStatus.lastSuccess;
    online = false;

    await expectLater(
      api.fetchDevices(),
      throwsA(isA<ApiException>()),
    );

    expect(api.syncStatus.isOffline, isTrue);
    expect(api.syncStatus.error, contains('Could not reach the server'));
    expect(api.syncStatus.lastSuccess, lastSuccess);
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

  test('fetchDevices follows next links through every page', () async {
    final requestedUris = <Uri>[];
    final mock = MockClient((request) async {
      requestedUris.add(request.url);
      if (request.url.queryParameters['page'] == '2') {
        return http.Response(
          jsonEncode({
            'count': 2,
            'next': null,
            'previous': 'http://test.local/api/devices/',
            'results': [
              {'id': 2, 'name': 'Second phone', 'platform': 'android'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({
          'count': 2,
          'next': 'http://test.local/api/devices/?page=2',
          'previous': null,
          'results': [
            {'id': 1, 'name': 'First phone', 'platform': 'android'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local')
      ..accessToken = 'access';

    final devices = await api.fetchDevices();

    expect(devices.map((device) => device['name']), ['First phone', 'Second phone']);
    expect(requestedUris, hasLength(2));
    expect(requestedUris.last.path, '/api/devices/');
    expect(requestedUris.last.queryParameters['page'], '2');
  });

  test('password reset request and confirmation post the expected payloads',
      () async {
    final paths = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final mock = MockClient((request) async {
      paths.add(request.url.path);
      bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode({'detail': 'ok'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local');

    await api.requestPasswordReset(' Joshua@Example.com ');
    await api.confirmPasswordReset(
      email: 'Joshua@Example.com',
      token: ' reset-code ',
      newPassword: 'newpassw0rd456',
    );

    expect(paths, [
      '/api/auth/password-reset/',
      '/api/auth/password-reset/confirm/',
    ]);
    expect(bodies.first['email'], 'joshua@example.com');
    expect(bodies.last, {
      'email': 'joshua@example.com',
      'token': 'reset-code',
      'new_password': 'newpassw0rd456',
    });
  });

  test('deleteAccount confirms with a password and clears the session',
      () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({'detail': 'Account deleted.'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local')
      ..accessToken = 'access'
      ..refreshToken = 'refresh';

    await api.deleteAccount('secret123');

    expect(captured.method, 'POST');
    expect(captured.url.path, '/api/auth/delete-account/');
    expect(jsonDecode(captured.body)['password'], 'secret123');
    expect(api.hasSession, isFalse);
    expect(api.refreshToken, isNull);
  });

  test('setMonitoringEnabled posts the family-wide toggle', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'enabled': false,
          'devices': [
            {'id': 4, 'name': 'Alex phone', 'platform': 'android'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local')
      ..accessToken = 'access';

    final devices = await api.setMonitoringEnabled(false);

    expect(captured.url.path, '/api/devices/monitoring/');
    expect(captured.headers['Authorization'], 'Bearer access');
    expect(jsonDecode(captured.body), {'enabled': false});
    expect(devices.single['id'], 4);
  });

  test('updateProfile sends notification preferences', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'id': 1,
          'push_notifications_enabled': false,
          'email_summary_enabled': false,
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: mock, baseUrl: 'http://test.local')
      ..accessToken = 'access';

    await api.updateProfile(
      pushNotificationsEnabled: false,
      emailSummaryEnabled: false,
    );

    expect(captured.method, 'PATCH');
    expect(captured.url.path, '/api/auth/me/');
    expect(jsonDecode(captured.body), {
      'push_notifications_enabled': false,
      'email_summary_enabled': false,
    });
  });
}
