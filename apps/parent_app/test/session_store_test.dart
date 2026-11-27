import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:parent_app/services/session_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('returns null when no session is stored', () async {
    expect(await const SessionStore().load(), isNull);
  });

  test('round-trips the token pair', () async {
    const store = SessionStore();
    await store.save(
      const SessionTokens(access: 'access-token', refresh: 'refresh-token'),
    );

    final loaded = await store.load();

    expect(loaded?.access, 'access-token');
    expect(loaded?.refresh, 'refresh-token');
  });

  test('clear forgets the stored session', () async {
    const store = SessionStore();
    await store.save(
      const SessionTokens(access: 'access-token', refresh: 'refresh-token'),
    );

    await store.clear();

    expect(await store.load(), isNull);
  });
}
