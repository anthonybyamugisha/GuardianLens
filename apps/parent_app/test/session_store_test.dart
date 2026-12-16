import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:parent_app/services/session_store.dart';

void main() {
  const accessKey = 'guardianlens.parent.access';
  const refreshKey = 'guardianlens.parent.refresh';
  const expiresAtKey = 'guardianlens.parent.expiresAt';

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('returns null when no session is stored', () async {
    expect(await const SessionStore().load(), isNull);
  });

  test('round-trips the token pair and remembers a 7-day expiry', () async {
    const store = SessionStore();
    final expiry = DateTime.now().add(SessionStore.sessionLifetime);

    await store.save(
      SessionTokens(
        access: 'access-token',
        refresh: 'refresh-token',
        expiresAt: expiry,
      ),
    );

    final loaded = await store.load();

    expect(loaded?.access, 'access-token');
    expect(loaded?.refresh, 'refresh-token');
    expect(loaded!.expiresAt.millisecondsSinceEpoch,
        expiry.millisecondsSinceEpoch);
  });

  test('clears a session whose 7-day window has passed', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      accessKey: 'access-token',
      refreshKey: 'refresh-token',
      expiresAtKey: DateTime.now()
          .subtract(const Duration(days: 8))
          .millisecondsSinceEpoch
          .toString(),
    });
    const store = SessionStore();

    expect(await store.load(), isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(accessKey), isNull);
    expect(prefs.getString(refreshKey), isNull);
    expect(prefs.getString(expiresAtKey), isNull);
  });

  test('refreshing tokens does not extend the login window', () async {
    final originalExpiry = DateTime.now().add(const Duration(days: 3));
    SharedPreferences.setMockInitialValues(<String, Object>{
      accessKey: 'old-access',
      refreshKey: 'old-refresh',
      expiresAtKey: originalExpiry.millisecondsSinceEpoch.toString(),
    });
    const store = SessionStore();

    await store.save(
      SessionTokens(
        access: 'new-access',
        refresh: 'new-refresh',
        expiresAt: DateTime.now().add(const Duration(days: 7)),
      ),
    );

    final loaded = await store.load();

    expect(loaded?.access, 'new-access');
    expect(loaded?.refresh, 'new-refresh');
    expect(loaded!.expiresAt.millisecondsSinceEpoch,
        originalExpiry.millisecondsSinceEpoch);
  });

  test('isSessionExpired detects and clears an expired session', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      accessKey: 'access-token',
      refreshKey: 'refresh-token',
      expiresAtKey: DateTime.now()
          .subtract(const Duration(days: 7, minutes: 1))
          .millisecondsSinceEpoch
          .toString(),
    });
    const store = SessionStore();

    expect(await store.isSessionExpired(), isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(accessKey), isNull);
    expect(prefs.getString(expiresAtKey), isNull);
  });

  test('isSessionExpired keeps a session inside the window', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      accessKey: 'access-token',
      refreshKey: 'refresh-token',
      expiresAtKey: DateTime.now()
          .add(const Duration(days: 6))
          .millisecondsSinceEpoch
          .toString(),
    });

    expect(await const SessionStore().isSessionExpired(), isFalse);
  });

  test('a legacy session without an expiry gets a fresh window', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      accessKey: 'access-token',
      refreshKey: 'refresh-token',
    });
    const store = SessionStore();

    final loaded = await store.load();

    expect(loaded?.access, 'access-token');
    expect(loaded!.expiresAt.isAfter(
      DateTime.now().add(const Duration(days: 6)),
    ), isTrue);
    expect(loaded.expiresAt.isBefore(
      DateTime.now().add(const Duration(days: 8)),
    ), isTrue);
  });
}
