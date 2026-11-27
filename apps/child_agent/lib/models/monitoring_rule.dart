import '../config/moderation_config.dart';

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
  });

  final String sensitivity;
  final int sampleIntervalSeconds;
  final List<String> monitoredPackages;
  final int version;
  final int acknowledgedVersion;
  final bool needsAcknowledgement;
  final bool monitoringEnabled;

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
      };

  factory MonitoringRule.fromJson(Map<String, dynamic> json) {
    final packages = json['monitored_packages'];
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
    );
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
