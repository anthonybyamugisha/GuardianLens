import 'package:child_agent/models/safety_notification.dart';
import 'package:child_agent/screens/safety_screen.dart';
import 'package:child_agent/screens/setup_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('setup flow validates pairing code and completes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var completed = false;
    await tester.pumpWidget(
      MaterialApp(home: SetupFlow(onComplete: () => completed = true)),
    );

    await tester.tap(find.text('Connect my device'));
    await tester.pumpAndSettle();
    expect(find.text('Connect your device'), findsOneWidget);

    final connectButton = find.widgetWithText(ElevatedButton, 'Connect device');
    expect(tester.widget<ElevatedButton>(connectButton).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'GL-4829');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(connectButton).onPressed, isNotNull);

    await tester.tap(connectButton);
    await tester.pumpAndSettle();
    expect(find.text('A few permissions'), findsOneWidget);

    await tester.tap(find.text('Allow permissions'));
    await tester.pumpAndSettle();
    expect(find.text("You're all set, Alex!"), findsOneWidget);

    await tester.tap(find.text('Go to my Home'));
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
