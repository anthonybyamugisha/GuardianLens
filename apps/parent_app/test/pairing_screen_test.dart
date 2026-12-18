import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:parent_app/screens/pairing_screen.dart';
import 'package:parent_app/services/api_client.dart';
import 'package:parent_app/theme.dart';

void main() {
  ApiClient fakePairingApi({
    Duration expiresIn = const Duration(minutes: 10),
  }) {
    final expiresAt = DateTime.now().toUtc().add(expiresIn).toIso8601String();
    return ApiClient(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/api/pairing/codes/')) {
          return http.Response(
            jsonEncode({
              'code': 'GL-ABCD-EFGH',
              'qr_payload': 'GL-ABCD-EFGH',
              'expires_at': expiresAt,
              'expires_in_seconds': 600,
            }),
            201,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      }),
    );
  }

  Future<void> pumpPairingScreen(
    WidgetTester tester, {
    required Size size,
    Duration expiresIn = const Duration(minutes: 10),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: PairingScreen(
            api: fakePairingApi(expiresIn: expiresIn),
            onSuccess: () {},
            onExpired: () {},
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('pairing code screen fits narrow phone widths', (tester) async {
    await pumpPairingScreen(tester, size: const Size(320, 640));

    expect(find.text('GL-ABCD-EFGH'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pairing expiry state fits narrow phone widths', (tester) async {
    await pumpPairingScreen(
      tester,
      size: const Size(320, 640),
      expiresIn: const Duration(seconds: -1),
    );

    expect(find.text('Code expired'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
