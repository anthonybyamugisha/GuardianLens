import 'package:child_agent/services/event_queue.dart';
import 'package:child_agent/services/rule_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> event(String id) => <String, dynamic>{
      'event_id': id,
      'category': 'sexual',
      'risk_level': 'high',
      'occurred_at': '2026-11-27T10:00:00.000Z',
    };

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('queued events survive a reload and de-duplicate by event id', () async {
    final queue = EventQueue();

    await queue.enqueue(event('event-1'));
    await queue.enqueue(event('event-2'));
    await queue.enqueue(event('event-1'));

    final freshQueue = EventQueue();
    final events = await freshQueue.load();

    expect(events.map((queued) => queued.eventId), ['event-2', 'event-1']);
    expect(await freshQueue.pendingCount(), 2);
  });

  test('failed uploads stay queued with a backoff and are retried later',
      () async {
    final queue = EventQueue(retryBase: const Duration(seconds: 30));
    await queue.enqueue(event('event-1'));
    final start = DateTime.utc(2026, 11, 27, 12);

    final failed = await queue.flush(
      now: start,
      upload: (_) async => throw Exception('offline'),
    );
    expect(failed.sent, 0);
    expect(failed.failed, 1);
    expect(failed.remaining, 1);

    final tooSoon = await queue.flush(
      now: start.add(const Duration(seconds: 10)),
      upload: (_) async => throw StateError('should not upload yet'),
    );
    expect(tooSoon.sent, 0);

    final sent = await queue.flush(
      now: start.add(const Duration(seconds: 40)),
      upload: (_) async {},
    );
    expect(sent.sent, 1);
    expect(sent.remaining, 0);
    expect(await queue.pendingCount(), 0);
  });

  test('a permanent error can stop the replay without losing entries',
      () async {
    final queue = EventQueue();
    await queue.enqueue(event('event-1'));
    await queue.enqueue(event('event-2'));

    final result = await queue.flush(
      upload: (_) async => throw Exception('unauthorized'),
      stopOnError: (error) => '$error'.contains('unauthorized'),
    );

    expect(result.stopped, isTrue);
    expect(result.sent, 0);
    expect(result.remaining, 2);

    await queue.clear();
    expect(await queue.pendingCount(), 0);
  });

  test('rule cache stores the last monitoring settings', () async {
    final cache = RuleCache();
    expect(await cache.load(), isNull);

    await cache.save(<String, dynamic>{
      'sensitivity': 'strict',
      'version': 4,
      'monitoring_enabled': true,
    });

    final cached = await RuleCache().load();
    expect(cached, isNotNull);
    expect(cached!.payload['sensitivity'], 'strict');
    expect(cached.payload['version'], 4);

    await cache.clear();
    expect(await cache.load(), isNull);
  });
}
