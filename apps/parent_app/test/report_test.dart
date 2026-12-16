import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:parent_app/models.dart';
import 'package:parent_app/theme.dart';

HistoryEntry entry({
  required String id,
  required String app,
  required Severity severity,
  required DateTime occurredAt,
  String event = 'Adult Content Detected',
  String detail = 'A visual scan HIGH risk',
}) {
  return HistoryEntry(
    id: id,
    app: app,
    event: event,
    detail: detail,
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
    entry(id: '1', app: 'Alex phone', severity: Severity.high, occurredAt: now),
    entry(
      id: '2',
      app: 'Alex phone',
      severity: Severity.low,
      occurredAt: now.subtract(const Duration(days: 2)),
      event: 'Violent Content Detected',
    ),
    entry(
      id: '3',
      app: 'Other device',
      severity: Severity.medium,
      occurredAt: now.subtract(const Duration(days: 10)),
    ),
  ];

  test('history filters by text, app, severity and date', () {
    final filtered = filterHistory(
      entries,
      query: 'violent',
      app: 'Alex phone',
      severity: Severity.low,
      range: ActivityRange.last7Days,
      now: now,
    );

    expect(filtered.map((item) => item.id), ['2']);
    expect(distinctActivityApps(entries), ['Alex phone', 'Other device']);
    expect(
      filterHistory(entries, range: ActivityRange.today, now: now).length,
      1,
    );
  });

  test('chart helpers count the trailing seven days and each severity', () {
    final points = activityByDay(entries, now: now);
    final counts = activityBySeverity(entries);

    expect(points, hasLength(7));
    expect(points.last.count, 1);
    expect(points[4].count, 1);
    expect(counts[Severity.high], 1);
    expect(counts[Severity.medium], 1);
    expect(counts[Severity.low], 1);
  });

  test('CSV export escapes commas, quotes and newlines', () {
    final csv = activityCsv([
      entry(
        id: '4',
        app: 'Alex, phone',
        severity: Severity.high,
        occurredAt: now,
        detail: 'Said "hi"\nnow',
      ),
    ]);
    final lines = csv.split('\r\n');

    expect(
      lines.first,
      'Date,Time,Device,Event,Details,Severity,Category',
    );
    expect(lines.last, contains('"Alex, phone"'));
    expect(lines.last, contains('"Said ""hi""\nnow"'));
    expect(lines.last, endsWith(',High,alert'));
  });
}
