import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:child_agent/services/api_client.dart';

void main() {
  test('redeemPairingCode returns the device credential', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'device': {
            'id': 4,
            'name': 'Alex phone',
            'platform': 'android',
          },
          'credential': '4.device-secret',
        }),
        201,
      );
    });
    final api = ChildApiClient(client: mock, baseUrl: 'http://test.local');

    final paired = await api.redeemPairingCode(
      code: ' GL-ABCD-EFGH ',
      name: 'Alex phone',
    );

    expect(paired.id, 4);
    expect(paired.name, 'Alex phone');
    expect(paired.credential, '4.device-secret');
    expect(captured.url.path, '/api/pairing/redeem/');
    expect(captured.headers.containsKey('Authorization'), isFalse);
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    expect(body['code'], 'GL-ABCD-EFGH');
    expect(body['name'], 'Alex phone');
    expect(body['platform'], 'android');
  });

  test('fetchRule uses the device credential and maps the rule', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'sensitivity': 'strict',
          'sample_interval_seconds': 5,
          'monitored_packages': ['com.google.android.youtube'],
          'version': 4,
          'acknowledged_version': 3,
          'needs_acknowledgement': true,
        }),
        200,
      );
    });
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.device-secret',
    );

    final rule = await api.fetchRule();

    expect(captured.url.path, '/api/device/rule/');
    expect(captured.headers['Authorization'], 'Device 4.device-secret');
    expect(rule.sensitivity, 'strict');
    expect(rule.sensitivityLabel, 'Strict');
    expect(rule.sampleInterval.inSeconds, 5);
    expect(rule.threshold, 0.25);
    expect(rule.version, 4);
    expect(rule.needsAcknowledgement, isTrue);
  });

  test('acknowledgeRule posts the applied version', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'sensitivity': 'standard',
          'sample_interval_seconds': 7,
          'monitored_packages': <String>[],
          'version': 4,
          'acknowledged_version': 4,
          'needs_acknowledgement': false,
        }),
        200,
      );
    });
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.device-secret',
    );

    final rule = await api.acknowledgeRule(4);

    expect(captured.url.path, '/api/device/rule/ack/');
    expect(jsonDecode(captured.body)['version'], 4);
    expect(rule.acknowledgedVersion, 4);
    expect(rule.needsAcknowledgement, isFalse);
  });

  test('submitEvent posts the moderation decision', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(jsonEncode({'event_id': 'abc'}), 201);
    });
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.device-secret',
    );

    await api.submitEvent(
      eventId: '11111111-1111-4111-8111-111111111111',
      category: 'sexual',
      riskLevel: 'high',
      decisionReason: 'visual',
      probability: 0.93,
      threshold: 0.4,
      warningShown: true,
      occurredAt: DateTime.utc(2026, 11, 18, 10, 30),
    );

    expect(captured.url.path, '/api/events/');
    expect(captured.headers['Authorization'], 'Device 4.device-secret');
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    expect(body['category'], 'sexual');
    expect(body['risk_level'], 'high');
    expect(body['decision_reason'], 'visual');
    expect(body['probability'], 0.93);
    expect(body['warning_shown'], isTrue);
    expect(body['occurred_at'], '2026-11-18T10:30:00.000Z');
  });

  test('a revoked credential surfaces a re-pair message', () async {
    final mock = MockClient(
      (_) async => http.Response('{"detail":"Invalid device credential."}', 401),
    );
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.stale',
    );

    await expectLater(
      api.fetchRule(),
      throwsA(
        isA<ApiException>()
            .having((error) => error.isUnauthorized, 'isUnauthorized', isTrue)
            .having(
              (error) => error.message,
              'message',
              contains('no longer linked'),
            ),
      ),
    );
  });

  test('unreachable server yields a connection message', () async {
    final mock = MockClient((_) async => throw Exception('offline'));
    final api = ChildApiClient(client: mock, baseUrl: 'http://test.local');

    await expectLater(
      api.redeemPairingCode(code: 'GL-ABCD-EFGH', name: 'Phone'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          contains('Could not reach the server'),
        ),
      ),
    );
  });

  test('fetchProfile reads this device record with its credential', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'id': 4,
          'name': 'Alex phone',
          'platform': 'android',
          'monitoring_enabled': true,
          'paired_at': '2026-12-01T10:00:00Z',
          'last_seen_at': '2026-12-18T09:30:00Z',
        }),
        200,
      );
    });
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.device-secret',
    );

    final profile = await api.fetchProfile();

    expect(captured.url.path, '/api/device/profile/');
    expect(captured.headers['Authorization'], 'Device 4.device-secret');
    expect(profile.id, 4);
    expect(profile.name, 'Alex phone');
    expect(profile.monitoringEnabled, isTrue);
    expect(profile.lastSeenAt, isNotNull);
  });

  test('sendHeartbeat posts to the child heartbeat endpoint', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(jsonEncode({'status': 'ok'}), 200);
    });
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.device-secret',
    );

    await api.sendHeartbeat();

    expect(captured.method, 'POST');
    expect(captured.url.path, '/api/device/heartbeat/');
    expect(captured.headers['Authorization'], 'Device 4.device-secret');
  });

  test('fetchRule reports when the parent paused monitoring', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'sensitivity': 'standard',
          'sample_interval_seconds': 7,
          'monitored_packages': <String>[],
          'version': 2,
          'acknowledged_version': 2,
          'needs_acknowledgement': false,
          'monitoring_enabled': false,
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.device-secret',
    );

    final rule = await api.fetchRule();

    expect(rule.monitoringEnabled, isFalse);
    expect(rule.isPaused, isTrue);
  });

  test('a rule without monitoring_enabled is treated as active', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'sensitivity': 'standard',
          'sample_interval_seconds': 7,
          'monitored_packages': <String>[],
          'version': 1,
          'acknowledged_version': 1,
          'needs_acknowledgement': false,
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.device-secret',
    );

    final rule = await api.fetchRule();

    expect(rule.monitoringEnabled, isTrue);
    expect(rule.isPaused, isFalse);
  });
}
