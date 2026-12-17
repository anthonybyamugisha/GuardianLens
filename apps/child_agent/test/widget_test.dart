import 'package:child_agent/screens/settings_screen.dart';
import 'package:child_agent/widgets/unsafe_warning.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('unsafe warning shows the safety message and confidence', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: UnsafeWarningDialog(score: 0.9)),
    );

    expect(find.text('Stop for a moment'), findsOneWidget);
    expect(find.text('Confidence: 90%'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'I understand'), findsOneWidget);
  });

  testWidgets('settings screen opens its notification information dialog', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SettingsScreen(onBack: () {})),
      ),
    );

    expect(find.text('My profile'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Notifications'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Your parent controls which alerts'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextButton, 'Got it'), findsOneWidget);
  });
}
