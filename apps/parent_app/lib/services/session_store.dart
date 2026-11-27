import 'package:shared_preferences/shared_preferences.dart';

/// The parent's JWT pair kept on disk between launches.
class SessionTokens {
  const SessionTokens({required this.access, required this.refresh});

  final String access;
  final String refresh;
}

/// Stores the parent session so reopening the app does not force a new login.
///
/// Every operation is best-effort: if the platform store is unavailable the
/// app keeps working with the in-memory session.
class SessionStore {
  const SessionStore();

  static const String _accessKey = 'guardianlens.parent.access';
  static const String _refreshKey = 'guardianlens.parent.refresh';

  Future<SessionTokens?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final access = (prefs.getString(_accessKey) ?? '').trim();
      if (access.isEmpty) return null;
      return SessionTokens(
        access: access,
        refresh: (prefs.getString(_refreshKey) ?? '').trim(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(SessionTokens tokens) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accessKey, tokens.access);
      if (tokens.refresh.isEmpty) {
        await prefs.remove(_refreshKey);
      } else {
        await prefs.setString(_refreshKey, tokens.refresh);
      }
    } catch (_) {
      // Persisting is a convenience; the in-memory session still works.
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_accessKey);
      await prefs.remove(_refreshKey);
    } catch (_) {
      // Nothing stored, nothing to clear.
    }
  }
}
