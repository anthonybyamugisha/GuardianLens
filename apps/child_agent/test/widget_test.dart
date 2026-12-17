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
