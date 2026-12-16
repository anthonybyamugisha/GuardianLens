import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One event kept on disk until the backend accepts it.
class QueuedEvent {
  const QueuedEvent({
    required this.body,
    required this.createdAt,
    this.attempts = 0,
    this.nextAttemptAt,
  });

  final Map<String, dynamic> body;
  final DateTime createdAt;
  final int attempts;
  final DateTime? nextAttemptAt;

  String get eventId => (body['event_id'] as String?) ?? '';

  QueuedEvent copyWith({
    int? attempts,
    DateTime? nextAttemptAt,
  }) {
    return QueuedEvent(
      body: body,
      createdAt: createdAt,
      attempts: attempts ?? this.attempts,
      nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'body': body,
        'created_at': createdAt.toUtc().toIso8601String(),
        'attempts': attempts,
        if (nextAttemptAt != null)
          'next_attempt_at': nextAttemptAt!.toUtc().toIso8601String(),
      };

  factory QueuedEvent.fromJson(Map<String, dynamic> json) {
    final body = json['body'];
    return QueuedEvent(
      body: body is Map
          ? Map<String, dynamic>.from(body)
          : <String, dynamic>{},
      createdAt: _date(json['created_at']) ?? DateTime.now(),
      attempts: _int(json['attempts']) ?? 0,
      nextAttemptAt: _date(json['next_attempt_at']),
    );
  }

  static DateTime? _date(dynamic value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  static int? _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}

/// Outcome of replaying the persisted queue.
class QueueFlushResult {
  const QueueFlushResult({
    required this.sent,
    required this.failed,
    required this.remaining,
    required this.stopped,
  });

  final int sent;
  final int failed;
  final int remaining;

  /// True when the caller asked the queue to stop, for example after the device
  /// credential was revoked.
  final bool stopped;
}

/// Persists event uploads so a poor connection never loses a moderation alert.
///
/// The backend de-duplicates on `event_id`, so replaying an entry that was
/// already accepted is harmless. Failed uploads are kept with a short backoff
/// and retried on the next flush.
class EventQueue {
  EventQueue({
    this.maxAge = const Duration(days: 7),
    this.maxEntries = 200,
    this.retryBase = const Duration(seconds: 30),
  });

  static const String storageKey = 'guardianlens.events.queue';

  final Duration maxAge;
  final int maxEntries;
  final Duration retryBase;

  Future<List<QueuedEvent>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return <QueuedEvent>[];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <QueuedEvent>[];
      final events = decoded
          .whereType<Map>()
          .map((item) => QueuedEvent.fromJson(Map<String, dynamic>.from(item)))
          .where((event) => event.body['event_id'] is String)
          .toList();
      final now = DateTime.now();
      events.removeWhere(
        (event) => now.difference(event.createdAt) > maxAge,
      );
      if (events.length > maxEntries) {
        events.removeRange(0, events.length - maxEntries);
      }
      return events;
    } on FormatException {
      return <QueuedEvent>[];
    }
  }

  Future<void> enqueue(Map<String, dynamic> body) async {
    final event = QueuedEvent(
      body: Map<String, dynamic>.from(body),
      createdAt: DateTime.now(),
    );
    final events = await load();
    // A repeated UUID must not create two alerts when the queue is replayed.
    events.removeWhere(
      (queued) => event.eventId.isNotEmpty && queued.eventId == event.eventId,
    );
    events.add(event);
    await save(events);
  }

  Future<void> save(List<QueuedEvent> events) async {
    final prefs = await SharedPreferences.getInstance();
    if (events.isEmpty) {
      await prefs.remove(storageKey);
      return;
    }
    await prefs.setString(
      storageKey,
      jsonEncode(events.map((event) => event.toJson()).toList()),
    );
  }

  /// Attempts every due event in order. Entries that fail are kept and given an
  /// exponential backoff capped at five minutes.
  Future<QueueFlushResult> flush({
    required Future<void> Function(Map<String, dynamic> body) upload,
    bool Function(Object error)? stopOnError,
    DateTime? now,
  }) async {
    final currentTime = now ?? DateTime.now();
    final events = await load();
    final remaining = <QueuedEvent>[];
    var sent = 0;
    var failed = 0;
    var stopped = false;

    for (var index = 0; index < events.length; index++) {
      final event = events[index];
      final due = event.nextAttemptAt;
      if (due != null && due.isAfter(currentTime)) {
        remaining.add(event);
        continue;
      }

      try {
        await upload(Map<String, dynamic>.from(event.body));
        sent++;
      } catch (error) {
        if (stopOnError?.call(error) ?? false) {
          stopped = true;
          remaining
            ..add(event)
            ..addAll(events.skip(index + 1));
          break;
        }
        final attempts = event.attempts + 1;
        final backoffSeconds = retryBase.inSeconds * (1 << (attempts - 1).clamp(0, 4));
        final capped = backoffSeconds > 300 ? 300 : backoffSeconds;
        failed++;
        remaining.add(
          event.copyWith(
            attempts: attempts,
            nextAttemptAt: currentTime.add(Duration(seconds: capped)),
          ),
        );
      }
    }

    await save(remaining);
    return QueueFlushResult(
      sent: sent,
      failed: failed,
      remaining: remaining.length,
      stopped: stopped,
    );
  }

  Future<int> pendingCount() async => (await load()).length;

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }
}
