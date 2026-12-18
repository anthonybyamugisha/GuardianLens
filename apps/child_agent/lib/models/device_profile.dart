/// The paired device's own record as reported by the backend.
class DeviceProfile {
  const DeviceProfile({
    required this.id,
    required this.name,
    required this.platform,
    required this.monitoringEnabled,
    this.pairedAt,
    this.lastSeenAt,
  });

  final int id;
  final String name;
  final String platform;
  final bool monitoringEnabled;
  final DateTime? pairedAt;
  final DateTime? lastSeenAt;

  factory DeviceProfile.fromJson(Map<String, dynamic> json) {
    return DeviceProfile(
      id: _asInt(json['id']) ?? 0,
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? (json['name'] as String).trim()
          : 'This device',
      platform: (json['platform'] as String?) ?? 'android',
      monitoringEnabled: json['monitoring_enabled'] != false,
      pairedAt: _asDate(json['paired_at']),
      lastSeenAt: _asDate(json['last_seen_at']),
    );
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static DateTime? _asDate(dynamic value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }
}
