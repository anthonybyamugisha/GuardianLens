import 'package:shared_preferences/shared_preferences.dart';

import '../models/monitoring_rule.dart';
import 'screen_capture.dart';

/// Result of checking a rule's per-app schedule and daily limits.
class AppControlDecision {
  const AppControlDecision({required this.allowed, this.reason});

  final bool allowed;
  final String? reason;
}

/// Enforces the plain-language controls the parent configured for each app.
///
/// Usage is stored per calendar day (and pruned after a week). When the Android
/// foreground-package lookup is unavailable, time is counted against every
/// configured app, which errs on the side of the parent's limits.
class AppControlGate {
  AppControlGate({this.storageKey = 'guardianlens.app-controls.usage'});

  final String storageKey;

  Map<String, Map<String, int>> _parse(String? raw) {
    if (raw == null || raw.isEmpty) return <String, Map<String, int>>{};

    // Saved as `day|package=seconds` so the format stays readable and needs no
    // extra dependency. The native monitor uses the same format.
    final days = <String, Map<String, int>>{};
    for (final entry in raw.split(';')) {
      if (entry.isEmpty) continue;
      final parts = entry.split('=');
      if (parts.length != 2) continue;
      final dayAndPackage = parts[0].split('|');
      if (dayAndPackage.length != 2) continue;
      final seconds = int.tryParse(parts[1]);
      if (seconds == null) continue;
      days
          .putIfAbsent(dayAndPackage[0], () => <String, int>{})[dayAndPackage[1]] =
          seconds;
    }
    return days;
  }

  Future<Map<String, Map<String, int>>> _load() async {
    final nativeRaw = await const ScreenCapture().loadUsageRaw();
    if (nativeRaw != null) return _parse(nativeRaw);
    final prefs = await SharedPreferences.getInstance();
    return _parse(prefs.getString(storageKey));
  }

  Future<void> _save(Map<String, Map<String, int>> days) async {
    final entries = <String>[];
    for (final day in days.keys.toList()..sort()) {
      for (final package in days[day]!.keys.toList()..sort()) {
        final seconds = days[day]![package]!;
        if (seconds > 0) entries.add('$day|$package=$seconds');
      }
    }
    final raw = entries.join(';');
    if (await const ScreenCapture().saveUsageRaw(raw)) return;
    final prefs = await SharedPreferences.getInstance();
    if (raw.isEmpty) {
      await prefs.remove(storageKey);
    } else {
      await prefs.setString(storageKey, raw);
    }
  }

  static String _dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  List<String> _targets(MonitoringRule rule, String? package) {
    if (package != null && rule.appControls.containsKey(package)) {
      return <String>[package];
    }
    return rule.appControls.keys.toList()..sort();
  }

  bool _windowAllows(AppControl control, DateTime now) {
    if (!control.hasWindow) return true;
    final minute = now.hour * 60 + now.minute;
    return minute >= control.startMinute! && minute < control.endMinute!;
  }

  bool _limitAllows(
    AppControl control,
    Map<String, Map<String, int>> days,
    String package,
    DateTime now,
  ) {
    if (!control.hasLimit) return true;
    final used = days[_dayKey(now)]?[package] ?? 0;
    return used < control.dailyLimitMinutes! * 60;
  }

  /// Checks whether monitoring may run now. A known [package] is checked on
  /// its own; otherwise any configured app that is currently allowed is enough
  /// to keep protection running.
  Future<AppControlDecision> check(
    MonitoringRule rule, {
    String? package,
    DateTime? now,
  }) async {
    if (rule.appControls.isEmpty) {
      return const AppControlDecision(allowed: true);
    }

    final current = now ?? DateTime.now();
    final days = await _load();
    final targets = _targets(rule, package);
    for (final target in targets) {
      final control = rule.appControls[target]!;
      if (_windowAllows(control, current) &&
          _limitAllows(control, days, target, current)) {
        return const AppControlDecision(allowed: true);
      }
    }

    final first = rule.appControls[targets.first]!;
    final reason = !_windowAllows(first, current)
        ? 'Your parent set an app schedule. Protection is paused outside it.'
        : 'Your parent set a daily app limit. It will resume tomorrow.';
    return AppControlDecision(allowed: false, reason: reason);
  }

  /// Counts [elapsed] against the relevant app controls for today.
  Future<void> record(
    MonitoringRule rule,
    Duration elapsed, {
    String? package,
    DateTime? now,
  }) async {
    if (rule.appControls.isEmpty || elapsed.inSeconds <= 0) return;
    final current = now ?? DateTime.now();
    final days = await _load();
    final today = _dayKey(current);

    // Keep a short history so an old install does not grow forever.
    days.removeWhere((day, _) {
      final parsed = DateTime.tryParse(day);
      return parsed == null || current.difference(parsed).inDays > 7;
    });

    final totals = days.putIfAbsent(today, () => <String, int>{});
    for (final target in _targets(rule, package)) {
      totals[target] = (totals[target] ?? 0) + elapsed.inSeconds;
    }
    await _save(days);
  }

  Future<void> clear() async {
    if (await const ScreenCapture().clearUsageRaw()) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }
}
