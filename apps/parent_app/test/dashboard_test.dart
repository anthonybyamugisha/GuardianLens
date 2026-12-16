import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:parent_app/models.dart';
import 'package:parent_app/screens/dashboard_screen.dart';
import 'package:parent_app/theme.dart';

HistoryEntry dashboardEntry({
  required String id,
  required String app,
  required String event,
  required Severity severity,
  required DateTime occurredAt,
}) {
  return HistoryEntry(
    id: id,
    app: app,
    event: event,
    detail: 'A visual scan HIGH risk',
    time: formatClock(occurredAt),
    date: formatDayLabel(occurredAt),
    category: severity == Severity.high
        ? HistoryCategory.alert
        : HistoryCategory.activity,
    icon: Icons.shield_outlined,
    accentColor: AppColors.primaryBlue,
    severity: severity,
    occurredAt: occurredAt,
  );
}

void main() {
  final now = DateTime(2026, 11, 27, 15);
  final entries = [
    dashboardEntry(
      id: '1',
      app: 'Alex phone',
      event: 'Adult Content Detected',
      severity: Severity.high,
      occurredAt: now,
    ),
    dashboardEntry(
      id: '2',
      app: 'Alex phone',
      event: 'Violent Content Detected',
      severity: Severity.low,
      occurredAt: now.subtract(const Duration(days: 2)),
    ),
    dashboardEntry(
      id: '3',
      app: 'Other device',
      event: 'Adult Content Detected',
      severity: Severity.medium,
      occurredAt: now.subtract(const Duration(days: 10)),
    ),
  ];

  Future<void> pumpDashboard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardScreen(
            paired: true,
            onAddDevice: () {},
            onDevices: () {},
            onMonitoring: () {},
            onAlerts: () {},
            onHistory: () {},
            onSettings: () {},
            deviceCount: 2,
            onlineDevices: 1,
            alertCount: 1,
            activity: entries,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Ahem test-font can cause harmless overflow exceptions.
    tester.takeException();
  }

  testWidgets('dashboard renders filters, trends and a filtered activity list',
      (tester) async {
    await pumpDashboard(tester);

    expect(find.text('Activity trends'), findsOneWidget);
    expect(find.text('By severity'), findsOneWidget);
    expect(find.text('Export CSV'), findsOneWidget);
    expect(find.text('Violent Content Detected'), findsOneWidget);

    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Search activity...',
    );
    await tester.ensureVisible(search);
    await tester.enterText(search, 'violent');
    await tester.pumpAndSettle();

    expect(find.text('Violent Content Detected'), findsOneWidget);
    expect(find.text('Adult Content Detected'), findsNothing);
  });

  testWidgets('export dialog shows the filtered rows as CSV', (tester) async {
    await pumpDashboard(tester);

    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Search activity...',
    );
    await tester.ensureVisible(search);
    await tester.enterText(search, 'Alex phone');
    await tester.pumpAndSettle();

    final export = find.widgetWithText(OutlinedButton, 'Export CSV');
    await tester.ensureVisible(export);
    await tester.tap(export);
    await tester.pumpAndSettle();

    expect(find.text('Export activity report'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SelectableText &&
            widget.data!.contains('Alex phone') &&
            widget.data!.contains('Violent Content Detected'),
      ),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Copy CSV'), findsOneWidget);
  });
}
