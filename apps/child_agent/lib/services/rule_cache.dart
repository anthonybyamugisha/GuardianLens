import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// The last monitoring rule the child successfully downloaded.
class CachedRule {
  const CachedRule({
    required this.payload,
    required this.cachedAt,
  });

  final Map<String, dynamic> payload;
  final DateTime cachedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'rule': payload,
        'cached_at': cachedAt.toUtc().toIso8601String(),
      };

  factory CachedRule.fromJson(Map<String, dynamic> json) {
    final rule = json['rule'];
    final cachedAt = json['cached_at'];
    return CachedRule(
      payload: rule is Map ? Map<String, dynamic>.from(rule) : <String, dynamic>{},
      cachedAt:
          cachedAt is String ? DateTime.tryParse(cachedAt)?.toLocal() ?? DateTime.now() : DateTime.now(),
    );
  }
}

/// Keeps monitoring usable when the parent's server cannot be reached.
class RuleCache {
  static const String storageKey = 'guardianlens.rule.cache';

  Future<void> save(Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      storageKey,
      jsonEncode(
        CachedRule(payload: payload, cachedAt: DateTime.now()).toJson(),
      ),
    );
  }

  Future<CachedRule?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final cached = CachedRule.fromJson(Map<String, dynamic>.from(decoded));
      return cached.payload.isEmpty ? null : cached;
    } on FormatException {
      return null;
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }
}
