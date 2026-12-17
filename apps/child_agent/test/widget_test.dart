import 'package:child_agent/screens/settings_screen.dart';
import 'package:child_agent/widgets/warning_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
