/// A monitored application with icon and colour metadata.
///
/// Mirrors the `MonitoredApp` type from the reference `data.ts` in the
/// childapp-UI React repo.
class MonitoredApp {
  const MonitoredApp({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
  });

  factory MonitoredApp.fromJson(Map<String, dynamic> json) => MonitoredApp(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String,
        icon: json['icon'] as String,
        iconColor: json['iconColor'] as String,
        iconBg: json['iconBg'] as String,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'description': description,
        'icon': icon,
        'iconColor': iconColor,
        'iconBg': iconBg,
      };

  final String id;
  final String name;
  final String description;
  final String icon; // 'video' | 'message' | 'globe' | 'camera'
  final String iconColor; // hex colour string
  final String iconBg; // hex colour string
}