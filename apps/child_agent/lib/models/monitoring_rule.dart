import '../config/moderation_config.dart';

/// Allowed window and daily monitoring budget for one app.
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

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (hasWindow) ...{
          'start_minute': startMinute,
          'end_minute': endMinute,
        },
        if (hasLimit) 'daily_limit_minutes': dailyLimitMinutes,
      };

  factory AppControl.fromJson(Map<String, dynamic> json) => AppControl(
        startMinute: MonitoringRule._asInt(json['start_minute']),
        endMinute: MonitoringRule._asInt(json['end_minute']),
        dailyLimitMinutes: MonitoringRule._asInt(json['daily_limit_minutes']),
      );
}

/// The monitoring rule the parent configured for this device.
class MonitoringRule {
  const MonitoringRule({
    required this.sensitivity,
    required this.sampleIntervalSeconds,
    required this.monitoredPackages,
    required this.version,
    required this.acknowledgedVersion,
    required this.needsAcknowledgement,
    required this.monitoringEnabled,
    this.appControls = const <String, AppControl>{},
    this.controlExplanations = const <String>[],
  });

  final String sensitivity;
  final int sampleIntervalSeconds;
  final List<String> monitoredPackages;
  final int version;
  final int acknowledgedVersion;
  final bool needsAcknowledgement;
  final bool monitoringEnabled;
  final Map<String, AppControl> appControls;
  final List<String> controlExplanations;

  bool get isPaused => !monitoringEnabled;

  static const MonitoringRule defaults = MonitoringRule(
    sensitivity: 'standard',
    sampleIntervalSeconds: 7,
    monitoredPackages: <String>[],
    version: 1,
    acknowledgedVersion: 0,
    needsAcknowledgement: true,
    monitoringEnabled: true,
  );

  /// Decision threshold implied by the parent's sensitivity choice.
  ///
  /// The parent UI's Low/Balanced/Strict maps onto the backend's
  /// low/standard/strict values.
  double get threshold => switch (sensitivity) {
        'low' => 0.60,
        'strict' => 0.25,
        _ => ModerationConfig.unsafeThreshold,
      };

  Duration get sampleInterval => Duration(
        seconds: sampleIntervalSeconds.clamp(5, 10),
      );

  String get sensitivityLabel => switch (sensitivity) {
        'low' => 'Low',
        'strict' => 'Strict',
        _ => 'Balanced',
      };

  /// Shape written to the offline rule cache.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'sensitivity': sensitivity,
        'sample_interval_seconds': sampleIntervalSeconds,
        'monitored_packages': monitoredPackages,
        'version': version,
        'acknowledged_version': acknowledgedVersion,
        // A cached rule has already been applied locally; an acknowledgement
        // will be retried when the server is reachable again.
        'needs_acknowledgement': false,
        'monitoring_enabled': monitoringEnabled,
        'app_controls': appControls.map(
          (package, control) => MapEntry(package, control.toJson()),
        ),
        'control_explanations': controlExplanations,
      };

  factory MonitoringRule.fromJson(Map<String, dynamic> json) {
    final packages = json['monitored_packages'];
    final controls = json['app_controls'];
    final explanations = json['control_explanations'];
    return MonitoringRule(
      sensitivity: (json['sensitivity'] as String?) ?? 'standard',
      sampleIntervalSeconds: _asInt(json['sample_interval_seconds']) ?? 7,
      monitoredPackages: packages is List
          ? packages.whereType<String>().toList(growable: false)
          : const <String>[],
      version: _asInt(json['version']) ?? 1,
      acknowledgedVersion: _asInt(json['acknowledged_version']) ?? 0,
      needsAcknowledgement: json['needs_acknowledgement'] == true,
      // Older backend responses predate this field; assume monitoring is on.
      monitoringEnabled: json['monitoring_enabled'] != false,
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

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
