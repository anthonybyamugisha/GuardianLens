import 'dart:convert';

import 'package:child_agent/models/safety_notification.dart';
import 'package:child_agent/screens/safety_screen.dart';
import 'package:child_agent/screens/setup_flow.dart';
import 'package:child_agent/services/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('setup flow pairs the device and completes', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'device': {'id': 4, 'name': 'My phone', 'platform': 'android'},
          'credential': '4.device-secret',
        }),
        201,
      );
    });
    final api = ChildApiClient(client: mock, baseUrl: 'http://test.local');

    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SetupFlow(api: api, onComplete: () => completed = true),
      ),
    );

    await tester.tap(find.text('Connect my device'));
    await tester.pumpAndSettle();
    expect(find.text('Connect your device'), findsOneWidget);

    final connectButton = find.widgetWithText(ElevatedButton, 'Connect device');
    expect(tester.widget<ElevatedButton>(connectButton).onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('setup-pairing-code')),
      'GL-4829-ABCD',
    );
    await tester.pump();
    expect(tester.widget<ElevatedButton>(connectButton).onPressed, isNotNull);

    await tester.tap(connectButton);
    await tester.pumpAndSettle();

    expect(captured.url.path, '/api/pairing/redeem/');
    expect(api.credential, '4.device-secret');
    expect(find.text('A few permissions'), findsOneWidget);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text("You're all set!"), findsOneWidget);
    expect(find.text('My phone'), findsOneWidget);
    expect(find.text('Permission still needed'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(completed, isTrue);
  });

  testWidgets('safety notification opens its note and can be dismissed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SafetyNotification? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: SafetyScreen(
              selected: selected,
              onSelect: (notification) {
                setState(() => selected = notification);
              },
              onBack: () {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(
      find.text('Potentially inappropriate visual content detected'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Safety note'), findsOneWidget);
    expect(find.text('A positive next step'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('Safety'), findsOneWidget);
  });
}
