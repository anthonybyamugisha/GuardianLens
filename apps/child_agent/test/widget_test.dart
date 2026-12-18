import 'dart:convert';

import 'package:child_agent/screens/settings_screen.dart';
import 'package:child_agent/services/api_client.dart';
import 'package:child_agent/services/device_session.dart';
import 'package:child_agent/widgets/warning_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('warning overlay shows the unified blue safety message', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showWarningOverlay(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text("Let's take a moment"), findsOneWidget);
    expect(find.text('Suggested next step'), findsOneWidget);
    expect(find.textContaining('Confidence'), findsNothing);
    expect(find.widgetWithText(ElevatedButton, 'Got it'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Got it'));
    await tester.pumpAndSettle();

    expect(find.text("Let's take a moment"), findsNothing);
  });

  testWidgets('settings screen opens its notification information dialog', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: const Scaffold(body: SettingsScreen())),
    );

    expect(find.text('My profile'), findsNothing);
    expect(find.text('Profile'), findsNothing);
    expect(find.text('Connected parent'), findsNothing);
    expect(find.text('Monitoring permission'), findsNothing);
    expect(find.text('Granted'), findsNothing);
    expect(find.textContaining('support@guardianlens'), findsNothing);
    expect(find.textContaining('help center'), findsNothing);
    expect(find.text('Alex'), findsNothing);
    expect(find.textContaining('Sarah'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Notifications'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('When GuardianLens flags something'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextButton, 'Got it'), findsOneWidget);
  });

  testWidgets('settings screen privacy dialog describes on-device checks', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: const Scaffold(body: SettingsScreen())),
    );

    await tester.scrollUntilVisible(
      find.text('Safety & Privacy'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Safety & Privacy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Safety & Privacy'));
    await tester.pumpAndSettle();

    expect(find.textContaining('checked on this device'), findsOneWidget);
    expect(find.textContaining('short safety report'), findsOneWidget);
  });

  testWidgets('settings screen shows backend device and rule details', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final paths = <String>[];
    final mock = MockClient((request) async {
      paths.add('${request.method} ${request.url.path}');
      if (request.url.path == '/api/device/profile/') {
        return http.Response(
          jsonEncode({
            'id': 4,
            'name': 'Backend phone',
            'platform': 'android',
            'monitoring_enabled': true,
            'last_seen_at': '2026-12-18T09:30:00Z',
          }),
          200,
        );
      }
      if (request.url.path == '/api/device/rule/') {
        return http.Response(
          jsonEncode({
            'sensitivity': 'strict',
            'sample_interval_seconds': 5,
            'monitored_packages': ['com.google.android.youtube'],
            'app_controls': {
              'com.google.android.youtube': {'daily_limit_minutes': 60},
            },
            'control_explanations': [
              'com.google.android.youtube: pauses after 1 hour a day.',
            ],
            'version': 2,
            'acknowledged_version': 2,
            'needs_acknowledgement': false,
            'monitoring_enabled': true,
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'status': 'ok'}), 200);
    });
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.device-secret',
    );
    const session = DeviceSession(
      deviceId: 4,
      deviceName: 'Local phone',
      platform: 'android',
      credential: '4.device-secret',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsScreen(api: api, session: session),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(paths, contains('POST /api/device/heartbeat/'));
    expect(paths, contains('GET /api/device/profile/'));
    expect(paths, contains('GET /api/device/rule/'));
    expect(find.text('Backend phone'), findsOneWidget);
    expect(find.text('Connected to your parent'), findsOneWidget);
    expect(
      find.textContaining('checks YouTube at Strict sensitivity'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('App schedules and limits'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('App schedules and limits'), findsOneWidget);
    expect(find.textContaining('pauses after 1 hour a day'), findsOneWidget);
  });

  testWidgets('settings screen skips heartbeat while parent paused monitoring', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final paths = <String>[];
    final mock = MockClient((request) async {
      paths.add('${request.method} ${request.url.path}');
      if (request.url.path == '/api/device/profile/') {
        return http.Response(
          jsonEncode({
            'id': 4,
            'name': 'Backend phone',
            'platform': 'android',
            'monitoring_enabled': false,
          }),
          200,
        );
      }
      if (request.url.path == '/api/device/rule/') {
        return http.Response(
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
        );
      }
      return http.Response(jsonEncode({'status': 'ok'}), 200);
    });
    final api = ChildApiClient(
      client: mock,
      baseUrl: 'http://test.local',
      credential: '4.device-secret',
    );
    const session = DeviceSession(
      deviceId: 4,
      deviceName: 'Local phone',
      platform: 'android',
      credential: '4.device-secret',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsScreen(api: api, session: session),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(paths, contains('GET /api/device/profile/'));
    expect(paths, contains('GET /api/device/rule/'));
    expect(paths, isNot(contains('POST /api/device/heartbeat/')));
    expect(find.text('Connected to your parent'), findsOneWidget);
  });

  testWidgets('settings screen expands FAQ answers', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: const Scaffold(body: SettingsScreen())),
    );

    expect(
      find.textContaining('GuardianLens looks out for things like'),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      find.text('What does GuardianLens watch for?'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('What does GuardianLens watch for?'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('GuardianLens looks out for things like'),
      findsOneWidget,
    );
  });
}
