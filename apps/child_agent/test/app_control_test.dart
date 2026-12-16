import 'package:child_agent/models/monitoring_rule.dart';
import 'package:child_agent/services/app_control_gate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

MonitoringRule ruleWith(Map<String, AppControl> controls) => MonitoringRule(
      sensitivity: 'standard',
      sampleIntervalSeconds: 7,
      monitoredPackages: controls.keys.toList(),
      version: 2,
      acknowledgedVersion: 2,
      needsAcknowledgement: false,
      monitoringEnabled: true,
      appControls: controls,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('app controls survive a cache round trip', () {
    final rule = MonitoringRule.fromJson({
      'sensitivity': 'strict',
      'monitored_packages': ['com.youtube'],
      'app_controls': {
        'com.youtube': {
          'start_minute': 16 * 60,
          'end_minute': 20 * 60,
          'daily_limit_minutes': 90,
        },
      },
      'control_explanations': ['com.youtube: pauses after 1 hour 30 minutes.'],
      'version': 3,
      'monitoring_enabled': true,
    });

    final cached = MonitoringRule.fromJson(rule.toJson());
    final control = cached.appControls['com.youtube']!;

    expect(control.startMinute, 960);
    expect(control.endMinute, 1200);
    expect(control.dailyLimitMinutes, 90);
    expect(control.toJson(), {
      'start_minute': 960,
      'end_minute': 1200,
      'daily_limit_minutes': 90,
    });
    expect(cached.controlExplanations, [
      'com.youtube: pauses after 1 hour 30 minutes.'
    ]);
  });

  test('the gate blocks outside a window and after the daily limit', () async {
    final gate = AppControlGate(storageKey: 'test-window');
    final rule = ruleWith({
      'com.youtube': const AppControl(
        startMinute: 16 * 60,
        endMinute: 20 * 60,
        dailyLimitMinutes: 1,
      ),
    });
    final outside = DateTime(2026, 11, 27, 12);
    final inside = DateTime(2026, 11, 27, 17);

    final early = await gate.check(rule, package: 'com.youtube', now: outside);
    expect(early.allowed, isFalse);
    expect(early.reason, contains('schedule'));

    final allowed = await gate.check(rule, package: 'com.youtube', now: inside);
    expect(allowed.allowed, isTrue);
    expect(allowed.reason, isNull);

    await gate.record(
      rule,
      const Duration(minutes: 1),
      package: 'com.youtube',
      now: inside,
    );
    final exhausted =
        await gate.check(rule, package: 'com.youtube', now: inside);
    expect(exhausted.allowed, isFalse);
    expect(exhausted.reason, contains('limit'));
  });

  test('unknown apps count against every control and clear removes usage',
      () async {
    final gate = AppControlGate(storageKey: 'test-shared-usage');
    final rule = ruleWith({
      'com.youtube': const AppControl(dailyLimitMinutes: 1),
      'com.chrome': const AppControl(dailyLimitMinutes: 1),
    });
    final now = DateTime(2026, 11, 27, 14);

    await gate.record(rule, const Duration(minutes: 1), now: now);

    for (final package in rule.appControls.keys) {
      final decision = await gate.check(rule, package: package, now: now);
      expect(decision.allowed, isFalse);
    }

    await gate.clear();
    final fresh = await gate.check(rule, package: 'com.youtube', now: now);
    expect(fresh.allowed, isTrue);
  });
}
