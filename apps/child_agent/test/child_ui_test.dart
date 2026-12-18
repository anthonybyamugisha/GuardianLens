import 'dart:convert';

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

  void usePhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('setup flow scans or enters code, sets child name and completes', (
    tester,
  ) async {
    usePhoneSize(tester);

    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'device': {
            'id': 4,
            'name': body['name'],
            'platform': 'android',
          },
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

    expect(find.text('Set up child\u2019s phone'), findsOneWidget);
    expect(find.textContaining('your parent'), findsNothing);

    await tester.tap(find.text('Set up child\u2019s phone'));
    await tester.pumpAndSettle();

    // Pairing step offers an explicit QR action and manual entry, with no
    // decorative QR tile, and speaks to the parent setting up the phone.
    expect(find.text('Pair your child\u2019s phone'), findsOneWidget);
    expect(find.textContaining('your parent'), findsNothing);
    expect(find.byKey(const Key('setup-scan-qr')), findsOneWidget);
    expect(find.text('Scan QR Code'), findsOneWidget);
    expect(find.byIcon(Icons.qr_code_2), findsNothing);
    expect(find.text('Enter code manually'), findsOneWidget);
    expect(find.text('Set Child name'), findsNothing);

    final continueButton = find.widgetWithText(ElevatedButton, 'Continue');
    expect(tester.widget<ElevatedButton>(continueButton).onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('setup-pairing-code')),
      'GL-4829-ABCD',
    );
    await tester.pump();
    expect(tester.widget<ElevatedButton>(continueButton).onPressed, isNotNull);

    await tester.tap(continueButton);
    await tester.pumpAndSettle();

    // Child name is a separate step and uses parent-facing wording.
    expect(find.text('Set Child name'), findsOneWidget);
    expect(find.text('Child name'), findsOneWidget);
    expect(find.text('Device name'), findsNothing);
    expect(find.textContaining('your parent'), findsNothing);
    expect(find.byKey(const Key('setup-paired-code')), findsOneWidget);
    expect(find.text('GL-4829-ABCD'), findsOneWidget);

    final connectButton = find.widgetWithText(
      ElevatedButton,
      'Connect child\u2019s phone',
    );
    expect(tester.widget<ElevatedButton>(connectButton).onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('setup-child-name')),
      'Alex',
    );
    await tester.pump();
    expect(tester.widget<ElevatedButton>(connectButton).onPressed, isNotNull);

    await tester.tap(connectButton);
    await tester.pumpAndSettle();

    expect(captured.url.path, '/api/pairing/redeem/');
    expect(jsonDecode(captured.body)['name'], 'Alex');
    expect(api.credential, '4.device-secret');
    expect(find.text('A few permissions'), findsOneWidget);
    expect(find.textContaining('your parent'), findsNothing);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text("You're all set!"), findsOneWidget);
    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('Permission still needed'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(completed, isTrue);
  });

  testWidgets('going back from child name keeps the entered pairing code', (
    tester,
  ) async {
    usePhoneSize(tester);
    final mock = MockClient((request) async {
      return http.Response('{}', 200);
    });
    final api = ChildApiClient(client: mock, baseUrl: 'http://test.local');

    await tester.pumpWidget(
      MaterialApp(
        home: SetupFlow(api: api, onComplete: () {}),
      ),
    );

    await tester.tap(find.text('Set up child\u2019s phone'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('setup-pairing-code')),
      'GL-1234-ABCD',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Set Child name'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('Pair your child\u2019s phone'), findsOneWidget);
    final field = tester.widget<TextField>(
      find.byKey(const Key('setup-pairing-code')),
    );
    expect(field.controller?.text, 'GL-1234-ABCD');
  });
}
