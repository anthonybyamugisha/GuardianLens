/// A safety notification produced by the on-device moderation system.
///
/// Mirrors the `SafetyNotification` type from the reference `data.ts` in the
/// childapp-UI React repo.
class SafetyNotification {
  const SafetyNotification({
    required this.id,
    required this.app,
    required this.category,
    required this.title,
    required this.explanation,
    required this.nextStep,
    required this.time,
    required this.date,
    this.severity,
    required this.icon,
    required this.severityColor,
    required this.severityBg,
  });

  factory SafetyNotification.fromJson(Map<String, dynamic> json) =>
      SafetyNotification(
        id: json['id'] as String,
        app: json['app'] as String,
        category: json['category'] as String,
        title: json['title'] as String,
        explanation: json['explanation'] as String,
        nextStep: json['nextStep'] as String,
        time: json['time'] as String,
        date: json['date'] as String,
        severity: json['severity'] as String?,
        icon: json['icon'] as String,
        severityColor: json['severityColor'] as String,
        severityBg: json['severityBg'] as String,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'app': app,
        'category': category,
        'title': title,
        'explanation': explanation,
        'nextStep': nextStep,
        'time': time,
        'date': date,
        'severity': severity,
        'icon': icon,
        'severityColor': severityColor,
        'severityBg': severityBg,
      };

  final String id;
  final String app;
  final String category;
  final String title;
  final String explanation;
  final String nextStep;
  final String time;
  final String date;
  final String? severity; // 'high' | 'medium' | 'low' | null
  final String icon; // 'video' | 'message' | 'globe' | 'camera'
  final String severityColor; // hex colour string
  final String severityBg; // hex colour string
}