import 'package:flutter/material.dart';

import 'theme.dart';

enum Sensitivity { low, balanced, strict }

extension SensitivityLabel on Sensitivity {
  String get label => switch (this) {
        Sensitivity.low => 'Low',
        Sensitivity.balanced => 'Balanced',
        Sensitivity.strict => 'Strict',
      };

  String get description => switch (this) {
        Sensitivity.low => 'Only clearly risky content is flagged.',
        Sensitivity.balanced => 'Recommended - catches most risky content.',
        Sensitivity.strict => 'Flags anything that might be risky.',
      };
}

Sensitivity sensitivityFromApi(String? value) => switch (value) {
      'low' => Sensitivity.low,
      'strict' => Sensitivity.strict,
      _ => Sensitivity.balanced,
    };

String sensitivityToApi(Sensitivity value) => switch (value) {
      Sensitivity.low => 'low',
      Sensitivity.balanced => 'standard',
      Sensitivity.strict => 'strict',
    };

enum Severity { high, medium, low }

Severity severityFromRisk(String? riskLevel) => switch (riskLevel) {
      'high' => Severity.high,
      'medium' => Severity.medium,
      _ => Severity.low,
    };

extension SeverityColors on Severity {
  Color get color => switch (this) {
        Severity.high => AppColors.dangerRed,
        Severity.medium => AppColors.warningOrange,
        Severity.low => AppColors.primaryBlueLight,
      };

  Color background(AppPalette palette) => switch (this) {
        Severity.high => palette.paleRedSurface,
        Severity.medium => palette.paleOrangeSurface,
        Severity.low => palette.paleBlueSurface,
      };
}

enum HistoryCategory { alert, activity }

/// Optional, per-app limits applied by the child device.
///
/// Times are minutes from midnight (0–1440). `null` means "any time" or
/// "no daily limit"; the backend validates the same shape.
class AppControl {
  const AppControl({
    this.startMinute,
    this.endMinute,
    this.dailyLimitMinutes,
  });

  final int? startMinute;
  final int? endMinute;
  final int? dailyLimitMinutes;

  bool get hasWindow => startMinute != null && endMinute != null;
  bool get hasLimit => dailyLimitMinutes != null;
  bool get isEmpty => !hasWindow && !hasLimit;

  String get summary {
    final parts = <String>[];
    if (hasWindow) {
      parts.add('${_formatMinute(startMinute!)}–${_formatMinute(endMinute!)}');
    }
    if (hasLimit) {
      parts.add('${_formatMinutes(dailyLimitMinutes!)}/day');
    }
    return parts.join(' · ');
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (hasWindow) ...{
          'start_minute': startMinute,
          'end_minute': endMinute,
        },
        if (hasLimit) 'daily_limit_minutes': dailyLimitMinutes,
      };

  factory AppControl.fromJson(Map<String, dynamic> json) {
    return AppControl(
      startMinute: _asInt(json['start_minute']),
      endMinute: _asInt(json['end_minute']),
      dailyLimitMinutes: _asInt(json['daily_limit_minutes']),
    );
  }

  static String _formatMinute(int minute) {
    final hour = minute ~/ 60;
    final padded = (minute % 60).toString().padLeft(2, '0');
    final suffix = hour >= 12 ? 'PM' : 'AM';
    final display = hour % 12 == 0 ? 12 : hour % 12;
    return '$display:$padded $suffix';
  }

  static String _formatMinutes(int minutes) {
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    if (hours == 0) return '${remainder}m';
    if (remainder == 0) return '${hours}h';
    return '${hours}h ${remainder}m';
  }
}

class MonitoredApp {
  final String name;
  final String description;
  final bool enabled;
  final Sensitivity sensitivity;
  final Color accentColor;
  final IconData icon;

  /// Backend package identifier (`com.google.android.youtube`, ...).
  final String? packageId;

  /// Optional allowed window and daily monitoring limit for this app.
  final AppControl control;

  const MonitoredApp({
    required this.name,
    required this.description,
    required this.enabled,
    required this.sensitivity,
    required this.accentColor,
    required this.icon,
    this.packageId,
    this.control = const AppControl(),
  });

  MonitoredApp copyWith({
    String? name,
    String? description,
    bool? enabled,
    Sensitivity? sensitivity,
    AppControl? control,
  }) {
    return MonitoredApp(
      name: name ?? this.name,
      description: description ?? this.description,
      enabled: enabled ?? this.enabled,
      sensitivity: sensitivity ?? this.sensitivity,
      accentColor: accentColor,
      icon: icon,
      packageId: packageId,
      control: control ?? this.control,
    );
  }
}

class AlertItem {
  final String id;
  final String app;
  final String title;
  final String detail;
  final String time;
  final Severity severity;
  final IconData icon;
  final Color accentColor;

  /// When the underlying event happened, when the backend reported it.
  final DateTime? occurredAt;

  /// Backend alert status (`pending`, `sent`, `failed` or `resolved`).
  final String status;

  const AlertItem({
    required this.id,
    required this.app,
    required this.title,
    required this.detail,
    required this.time,
    required this.severity,
    required this.icon,
    required this.accentColor,
    this.occurredAt,
    this.status = 'pending',
  });

  bool get isResolved => status == 'resolved';
}

class HistoryEntry {
  final String id;
  final String app;
  final String event;
  final String detail;
  final String time;
  final String date;
  final HistoryCategory category;
  final IconData icon;
  final Color accentColor;
  final String? alertId;

  const HistoryEntry({
    required this.id,
    required this.app,
    required this.event,
    required this.detail,
    required this.time,
    required this.date,
    required this.category,
    required this.icon,
    required this.accentColor,
    this.alertId,
  });
}

/// A child device as returned by `GET /api/devices/`.
class DeviceItem {
  const DeviceItem({
    required this.id,
    required this.name,
    required this.platform,
    required this.monitoringEnabled,
    required this.isRevoked,
    this.pairedAt,
    this.lastSeenAt,
    this.ruleVersion,
    this.ruleAcknowledgedVersion,
  });

  final int id;
  final String name;
  final String platform;
  final bool monitoringEnabled;
  final bool isRevoked;
  final DateTime? pairedAt;
  final DateTime? lastSeenAt;
  final int? ruleVersion;
  final int? ruleAcknowledgedVersion;

  bool get isOnline {
    final seen = lastSeenAt;
    if (seen == null) return false;
    return DateTime.now().difference(seen).inMinutes < 5;
  }

  bool get ruleSynced {
    if (ruleVersion == null || ruleAcknowledgedVersion == null) return false;
    return ruleAcknowledgedVersion == ruleVersion;
  }

  String get platformLabel => switch (platform) {
        'android' => 'Android',
        _ => platform.isEmpty ? 'Unknown' : platform,
      };

  String get lastSeenLabel {
    final seen = lastSeenAt;
    if (seen == null) return 'Never synced';
    return 'Last synced ${formatRelativeShort(seen)}';
  }

  factory DeviceItem.fromJson(Map<String, dynamic> json) {
    final rawName = (json['name'] as String?)?.trim() ?? '';
    return DeviceItem(
      id: _asInt(json['id']) ?? 0,
      name: rawName.isEmpty ? 'Child device' : rawName,
      platform: (json['platform'] as String?) ?? 'android',
      monitoringEnabled: json['monitoring_enabled'] == true,
      isRevoked: json['is_revoked'] == true,
      pairedAt: _asDate(json['paired_at']),
      lastSeenAt: _asDate(json['last_seen_at']),
      ruleVersion: _asInt(json['rule_version']),
      ruleAcknowledgedVersion: _asInt(json['rule_acknowledged_version']),
    );
  }
}

/// A device monitoring rule as returned by `GET /api/devices/<id>/rule/`.
class MonitoringRuleModel {
  const MonitoringRuleModel({
    required this.sensitivity,
    required this.sampleIntervalSeconds,
    required this.monitoredPackages,
    required this.version,
    required this.acknowledgedVersion,
    required this.needsAcknowledgement,
    this.appControls = const <String, AppControl>{},
    this.controlExplanations = const <String>[],
  });

  final Sensitivity sensitivity;
  final int sampleIntervalSeconds;
  final List<String> monitoredPackages;
  final int version;
  final int acknowledgedVersion;
  final bool needsAcknowledgement;
  final Map<String, AppControl> appControls;
  final List<String> controlExplanations;

  static const MonitoringRuleModel defaults = MonitoringRuleModel(
    sensitivity: Sensitivity.balanced,
    sampleIntervalSeconds: 7,
    monitoredPackages: <String>[],
    version: 1,
    acknowledgedVersion: 0,
    needsAcknowledgement: true,
  );

  factory MonitoringRuleModel.fromJson(Map<String, dynamic> json) {
    final packages = json['monitored_packages'];
    final controls = json['app_controls'];
    final explanations = json['control_explanations'];
    return MonitoringRuleModel(
      sensitivity: sensitivityFromApi(json['sensitivity'] as String?),
      sampleIntervalSeconds: _asInt(json['sample_interval_seconds']) ?? 7,
      monitoredPackages: packages is List
          ? packages.whereType<String>().toList(growable: false)
          : const <String>[],
      version: _asInt(json['version']) ?? 1,
      acknowledgedVersion: _asInt(json['acknowledged_version']) ?? 0,
      needsAcknowledgement: json['needs_acknowledgement'] == true,
      appControls: controls is Map
          ? {
              for (final entry in controls.entries)
                if (entry.key is String)
                  entry.key as String: entry.value is Map
                      ? AppControl.fromJson(
                          Map<String, dynamic>.from(entry.value as Map),
                        )
                      : const AppControl(),
            }
          : const <String, AppControl>{},
      controlExplanations: explanations is List
          ? explanations.whereType<String>().toList(growable: false)
          : const <String>[],
    );
  }
}

/// Package metadata used to translate backend identifiers into pretty rows.
class MonitoredAppInfo {
  const MonitoredAppInfo({
    required this.packageId,
    required this.name,
    required this.description,
    required this.icon,
    required this.accentColor,
    this.enabledByDefault = false,
  });

  final String packageId;
  final String name;
  final String description;
  final IconData icon;
  final Color accentColor;
  final bool enabledByDefault;
}

const List<MonitoredAppInfo> monitoredAppCatalog = [
  MonitoredAppInfo(
    packageId: 'com.google.android.youtube',
    name: 'YouTube',
    description: 'Video and content platform',
    icon: Icons.play_circle_fill,
    accentColor: AppColors.dangerRed,
    enabledByDefault: true,
  ),
  MonitoredAppInfo(
    packageId: 'com.zhiliaoapp.musically',
    name: 'TikTok',
    description: 'Short-form video platform',
    icon: Icons.music_note,
    accentColor: AppColors.purpleAccent,
    enabledByDefault: true,
  ),
  MonitoredAppInfo(
    packageId: 'com.instagram.android',
    name: 'Instagram',
    description: 'Photos, reels, and messages',
    icon: Icons.photo_camera,
    accentColor: AppColors.warningOrange,
  ),
  MonitoredAppInfo(
    packageId: 'com.android.chrome',
    name: 'Browser',
    description: 'Web browsing activity',
    icon: Icons.public,
    accentColor: AppColors.primaryBlueLight,
    enabledByDefault: true,
  ),
  MonitoredAppInfo(
    packageId: 'com.discord',
    name: 'Discord',
    description: 'Chat and communities',
    icon: Icons.chat_bubble,
    accentColor: AppColors.successGreen,
  ),
];

/// Build the monitoring list for a rule, falling back to the bundled catalog
/// when the device has not been configured yet.
List<MonitoredApp> appsFromRule(MonitoringRuleModel? rule) {
  final packages = rule?.monitoredPackages ?? const <String>[];
  final sensitivity = rule?.sensitivity ?? Sensitivity.balanced;

  final apps = <MonitoredApp>[
    for (final info in monitoredAppCatalog)
      MonitoredApp(
        name: info.name,
        description: info.description,
        enabled: packages.contains(info.packageId),
        sensitivity: sensitivity,
        accentColor: info.accentColor,
        icon: info.icon,
        packageId: info.packageId,
        control: rule?.appControls[info.packageId] ?? const AppControl(),
      ),
  ];

  for (final package in packages) {
    if (monitoredAppCatalog.any((info) => info.packageId == package)) continue;
    apps.add(
      MonitoredApp(
        name: packageLabel(package),
        description: 'Monitored package',
        enabled: true,
        sensitivity: sensitivity,
        accentColor: AppColors.primaryBlueLight,
        icon: Icons.apps,
        packageId: package,
        control: rule?.appControls[package] ?? const AppControl(),
      ),
    );
  }

  return apps;
}

/// Turns `com.example.some_app` into `Some App` for unknown packages.
String packageLabel(String package) {
  final segments =
      package.split('.').where((segment) => segment.trim().isNotEmpty).toList();
  final raw = (segments.isEmpty ? package : segments.last)
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .trim();
  if (raw.isEmpty) return package;
  return raw
      .split(RegExp(r'\s+'))
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

List<String> packagesFromApps(Iterable<MonitoredApp> apps) => [
      for (final app in apps)
        if (app.enabled)
          app.packageId ?? app.name.trim().toLowerCase().replaceAll(' ', '_'),
    ];

/// Only enabled apps with at least one restriction are sent to the backend.
Map<String, Map<String, dynamic>> appControlsFromApps(
  Iterable<MonitoredApp> apps,
) {
  final controls = <String, Map<String, dynamic>>{};
  for (final app in apps) {
    if (!app.enabled || app.control.isEmpty) continue;
    final package = app.packageId ?? app.name.trim().toLowerCase().replaceAll(' ', '_');
    if (package.isNotEmpty) controls[package] = app.control.toJson();
  }
  return controls;
}

List<MonitoredApp> initialApps() => appsFromRule(MonitoringRuleModel.defaults);

AlertItem alertItemFromApi(Map<String, dynamic> json) {
  final category = json['category'] as String?;
  final deviceName = (json['device_name'] as String?)?.trim();
  final appName =
      deviceName == null || deviceName.isEmpty ? 'Child device' : deviceName;
  final occurred = _asDate(json['occurred_at']) ??
      _asDate(json['created_at']) ??
      DateTime.now();

  return AlertItem(
    id: '${json['id'] ?? json['event_uuid'] ?? ''}',
    app: appName,
    title: labelForCategory(category),
    detail:
        '${labelForDecision(json['decision_reason'] as String?)} flagged this on $appName.',
    time: formatRelative(occurred),
    severity: severityFromRisk(json['risk_level'] as String?),
    icon: iconForCategory(category),
    accentColor: colorForCategory(category),
    occurredAt: occurred,
    status: (json['status'] as String?) ?? 'pending',
  );
}

HistoryEntry historyEntryFromApi(Map<String, dynamic> json) {
  final category = json['category'] as String?;
  final riskLevel = json['risk_level'] as String?;
  final deviceName = (json['device_name'] as String?)?.trim();
  final occurred = _asDate(json['occurred_at']) ??
      _asDate(json['created_at']) ??
      DateTime.now();
  final severity = severityFromRisk(riskLevel);
  final alertId = json['alert_id'];

  return HistoryEntry(
    id: '${json['event_id'] ?? occurred.microsecondsSinceEpoch}',
    app: deviceName == null || deviceName.isEmpty ? 'Child device' : deviceName,
    event: labelForCategory(category),
    detail:
        '${labelForDecision(json['decision_reason'] as String?)} · ${(riskLevel ?? 'low').toUpperCase()} risk',
    time: formatClock(occurred),
    date: formatDayLabel(occurred),
    category: severity == Severity.high
        ? HistoryCategory.alert
        : HistoryCategory.activity,
    icon: iconForCategory(category),
    accentColor: colorForCategory(category),
    alertId: alertId?.toString(),
  );
}

String labelForCategory(String? category) => switch (category) {
      'sexual' => 'Adult Content Detected',
      'violence' => 'Violent Content Detected',
      'text' => 'Risky Text Detected',
      _ => 'Content Flagged',
    };

IconData iconForCategory(String? category) => switch (category) {
      'sexual' => Icons.visibility,
      'violence' => Icons.warning_amber_rounded,
      'text' => Icons.chat_bubble,
      _ => Icons.shield_outlined,
    };

Color colorForCategory(String? category) => switch (category) {
      'sexual' => AppColors.dangerRed,
      'violence' => AppColors.warningOrange,
      'text' => AppColors.purpleAccent,
      _ => AppColors.primaryBlueLight,
    };

String labelForDecision(String? reason) => switch (reason) {
      'visual' => 'A visual scan',
      'text' => 'A text filter',
      'combined' => 'A combined visual and text scan',
      'manual' => 'A manual review',
      _ => 'An automated scan',
    };

String formatClock(DateTime when) {
  final hour = when.hour % 12 == 0 ? 12 : when.hour % 12;
  final minute = when.minute.toString().padLeft(2, '0');
  final suffix = when.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $suffix';
}

String formatRelative(DateTime when) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(when.year, when.month, when.day);
  final days = today.difference(day).inDays;
  final clock = formatClock(when);
  if (days <= 0) return 'Today, $clock';
  if (days == 1) return 'Yesterday, $clock';
  return '${_monthName(when.month)} ${when.day}, $clock';
}

String formatRelativeShort(DateTime when) {
  final diff = DateTime.now().difference(when);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${_monthName(when.month)} ${when.day}';
}

String formatDayLabel(DateTime when) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(when.year, when.month, when.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  return '${_monthName(when.month)} ${when.day}';
}

String _monthName(int month) => switch (month) {
      1 => 'Jan',
      2 => 'Feb',
      3 => 'Mar',
      4 => 'Apr',
      5 => 'May',
      6 => 'Jun',
      7 => 'Jul',
      8 => 'Aug',
      9 => 'Sep',
      10 => 'Oct',
      11 => 'Nov',
      12 => 'Dec',
      _ => '',
    };

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

DateTime? _asDate(dynamic value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}

