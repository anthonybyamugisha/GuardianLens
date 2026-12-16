import 'package:shared_preferences/shared_preferences.dart';

/// The parent's JWT pair kept on disk between launches.
class SessionTokens {
  const SessionTokens({
    required this.access,
    required this.refresh,
    required this.expiresAt,
  });

  final String access;
  final String refresh;

  /// Absolute expiry, set when the parent signs in.
  ///
  /// Refreshing an access token never moves this forward, so a session cannot
  /// be extended indefinitely just by keeping the app open.
  final DateTime expiresAt;
}

/// Stores the parent session so reopening the app does not force a new login.
///
/// Sessions are remembered for [SessionStore.sessionLifetime] (7 days). Every
/// operation is best-effort: if the platform store is unavailable the app keeps
/// working with the in-memory session.
class SessionStore {
  const SessionStore();

  static const String _accessKey = 'guardianlens.parent.access';
  static const String _refreshKey = 'guardianlens.parent.refresh';
  static const String _expiresAtKey = 'guardianlens.parent.expiresAt';

  /// How long a parent stays signed in after a successful login.
  static const Duration sessionLifetime = Duration(days: 7);

  Future<SessionTokens?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final access = (prefs.getString(_accessKey) ?? '').trim();
      if (access.isEmpty) return null;

      final refresh = (prefs.getString(_refreshKey) ?? '').trim();
      final expiresAt = _readExpiry(prefs);

      // Sessions saved before this expiry field existed get one full window
      // from this launch instead of being signed out unexpectedly.
      if (expiresAt == null) {
        final renewedAt = DateTime.now().add(sessionLifetime);
        final tokens = SessionTokens(
          access: access,
          refresh: refresh,
          expiresAt: renewedAt,
        );
        await save(tokens);
        return tokens;
      }

      if (!DateTime.now().isBefore(expiresAt)) {
        await clear();
        return null;
      }

      return SessionTokens(
        access: access,
        refresh: refresh,
        expiresAt: expiresAt,
      );
    } catch (_) {
      return null;
    }
  }

  /// True when a stored session has passed its 7-day window.
  ///
  /// Used when the app is resumed from the background. Storage failures are
  /// ignored so a transient platform error cannot sign the parent out.
  Future<bool> isSessionExpired() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getString(_accessKey) ?? '').trim().isEmpty) return false;
      final expiresAt = _readExpiry(prefs);
      if (expiresAt == null || DateTime.now().isBefore(expiresAt)) {
        return false;
      }
      await clear();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> save(SessionTokens tokens) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = _readExpiry(prefs);
      final now = DateTime.now();

      // Keep the original login expiry when access tokens are refreshed.
      final expiresAt = existing != null && now.isBefore(existing)
          ? existing
          : tokens.expiresAt;

      await prefs.setString(_accessKey, tokens.access);
      if (tokens.refresh.isEmpty) {
        await prefs.remove(_refreshKey);
      } else {
        await prefs.setString(_refreshKey, tokens.refresh);
      }
      await prefs.setString(
        _expiresAtKey,
        expiresAt.millisecondsSinceEpoch.toString(),
      );
    } catch (_) {
      // Persisting is a convenience; the in-memory session still works.
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_accessKey);
      await prefs.remove(_refreshKey);
      await prefs.remove(_expiresAtKey);
    } catch (_) {
      // Nothing stored, nothing to clear.
    }
  }

  DateTime? _readExpiry(SharedPreferences prefs) {
    final stored = prefs.getString(_expiresAtKey);
    if (stored == null || stored.isEmpty) return null;
    final millis = int.tryParse(stored);
    if (millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }
}
