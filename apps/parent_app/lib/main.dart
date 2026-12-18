import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'models.dart';
import 'screens/alerts_screen.dart';
import 'screens/alert_detail_screen.dart';
import 'screens/app_detail_screen.dart';
import 'screens/child_profiles_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/devices_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/history_screen.dart';
import 'screens/legal_screen.dart';
import 'screens/login_screen.dart';
import 'screens/monitoring_screen.dart';
import 'screens/pairing_result_screens.dart';
import 'screens/pairing_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/security_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/settings_sub_screens.dart';
import 'screens/signup_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/api_client.dart';
import 'services/child_profile_service.dart';
import 'services/session_store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppThemeMode.initialize();
  runApp(const GuardianLensApp());
}

class GuardianLensApp extends StatelessWidget {
  const GuardianLensApp({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeMode.notifier,
      builder: (context, mode, _) => MaterialApp(
        title: 'GuardianLens',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: AppRoot(httpClient: httpClient),
      ),
    );
  }
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<AppRoot> createState() => _AppRootState();
}

enum _Screen {
  childProfiles,
  welcome,
  login,
  signup,
  devices,
  dashboard,
  monitoring,
  appDetail,
  alerts,
  alertDetail,
  history,
  settings,
  settingsDevices,
  settingsNotifications,
  settingsPrivacy,
  pairing,
  pairingSuccess,
  pairingFailed,
  forgotPassword,
  legalPrivacyPolicy,
  legalTermsOfService,
  profile,
  security,
}

class _AppRootState extends State<AppRoot> with WidgetsBindingObserver {
  static const SessionStore _sessionStore = SessionStore();

  late final ApiClient _api = ApiClient(
    client: widget.httpClient,
    onSessionChanged: _persistSession,
    onSyncStatusChanged: _onSyncStatusChanged,
  );

  ApiSyncStatus _syncStatus = const ApiSyncStatus();

  /// True until the saved session has been checked on the first launch.
  bool _restoringSession = true;

  _Screen _screen = _Screen.welcome;
  _Screen _referrer = _Screen.settings;

  List<DeviceItem> _devices = const [];
  List<AlertItem> _alerts = const [];
  List<HistoryEntry> _history = const [];
  MonitoringRuleModel? _rule;
  List<MonitoredApp> _apps = initialApps();

  /// The signed-in parent, from `GET /api/auth/me/`.
  Map<String, dynamic>? _profile;

  bool _loadingDevices = false;
  bool _loadingAlerts = false;
  bool _loadingHistory = false;
  bool _loadingRule = false;

  String? _devicesError;
  String? _alertsError;
  String? _historyError;
  String? _ruleError;

  String _selectedAppName = 'YouTube';
  String _selectedAlertId = '';

  bool get _paired => _devices.isNotEmpty;

  DeviceItem? get _primaryDevice =>
      _devices.isEmpty ? null : _devices.first;

  String get _userEmail => (_profile?['email'] as String?)?.trim() ?? '';

  String get _userName {
    final name = (_profile?['name'] as String?)?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final local = _userEmail.split('@').first;
    if (local.isNotEmpty) return local;
    return 'Your profile';
  }

  String get _deviceLabel {
    if (_devices.isEmpty) return 'No children connected';
    if (_devices.length > 1) return '${_devices.length} children linked';
    final device = _devices.first;
    return '${device.name} · ${device.isOnline ? 'Connected' : 'Offline'}';
  }

  /// Alerts raised since midnight that have not been resolved.
  int get _alertsToday {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return _alerts.where((alert) {
      if (alert.isResolved) return false;
      final when = alert.occurredAt;
      if (when == null) return false;
      return DateTime(when.year, when.month, when.day) == today;
    }).length;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restoreSession();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_restoringSession || !_api.hasSession) return;

    // The 7-day window is absolute, so resuming after it expires requires a
    // fresh login even if the app process was never killed.
    _sessionStore.isSessionExpired().then((expired) {
      if (expired && mounted) _signOut();
    });
  }

  void _persistSession(String? access, String? refresh) {
    if ((access ?? '').isEmpty) {
      _sessionStore.clear();
      return;
    }
    _sessionStore.save(
      SessionTokens(
        access: access!,
        refresh: refresh ?? '',
        expiresAt: DateTime.now().add(SessionStore.sessionLifetime),
      ),
    );
  }

  void _onSyncStatusChanged(ApiSyncStatus status) {
    if (!mounted) return;
    setState(() => _syncStatus = status);
  }

  String get _lastSyncLabel {
    final last = _syncStatus.lastSuccess;
    if (_syncStatus.isOffline) {
      return last == null
          ? 'Offline — showing saved information'
          : 'Offline — last synced ${formatRelativeShort(last)}';
    }
    return last == null ? 'Waiting for first sync' : 'Last synced ${formatRelativeShort(last)}';
  }

  /// Reopens the last session when the stored tokens are still valid.
  Future<void> _restoreSession() async {
    final tokens = await _sessionStore.load();
    if (!mounted) return;
    if (tokens == null) {
      setState(() => _restoringSession = false);
      return;
    }

    _api.accessToken = tokens.access;
    _api.refreshToken = tokens.refresh;
    try {
      final profile = await _api.me();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _restoringSession = false;
      });
      await _loadDevices();
      if (!mounted) return;
      _go(_Screen.devices);
    } catch (error) {
      // Only a rejected token means "logged out"; network/server errors keep
      // the stored tokens so a poor connection does not sign the parent out.
      if (error is ApiException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        _api.clearSession();
      }
      if (!mounted) return;
      setState(() => _restoringSession = false);
    }
  }

  void _go(_Screen screen) {
    setState(() => _screen = screen);
    _loadFor(screen);
  }

  void _loadFor(_Screen screen) {
    switch (screen) {
      case _Screen.devices:
        _loadDevices();
      case _Screen.dashboard:
        _refreshAll();
      case _Screen.alerts:
        _loadAlerts();
      case _Screen.history:
        _loadHistory();
      case _Screen.monitoring:
        final device = _primaryDevice;
        if (device != null) _loadRule(device);
      case _Screen.settings:
        _loadProfile();
      case _Screen.settingsDevices:
        _loadDevices();
      default:
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // Data loading
  // ---------------------------------------------------------------------------

  Future<void> _refreshAll() async {
    await _loadDevices();
    if (!mounted) return;
    await Future.wait([_loadProfile(), _loadAlerts(), _loadHistory()]);
  }

  Future<void> _loadProfile() async {
    try {
      final data = await _api.me();
      if (!mounted) return;
      setState(() => _profile = data);
    } catch (_) {
      // Profile details are cosmetic; keep whatever was loaded last time.
    }
  }

  Future<void> _loadDevices() async {
    if (!mounted) return;
    setState(() {
      _loadingDevices = true;
      _devicesError = null;
    });
    try {
      final raw = await _api.fetchDevices();
      final devices = raw
          .map(DeviceItem.fromJson)
          .where((device) => !device.isRevoked)
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _devices = devices;
        _loadingDevices = false;
      });
      final device = devices.isEmpty ? null : devices.first;
      if (device != null) {
        await _loadRule(device);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingDevices = false;
        _devicesError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingDevices = false;
        _devicesError = 'Could not load your devices.';
      });
    }
  }

  Future<void> _loadAlerts() async {
    if (!mounted) return;
    setState(() {
      _loadingAlerts = true;
      _alertsError = null;
    });
    try {
      final raw = await _api.fetchAlerts();
      if (!mounted) return;
      setState(() {
        _alerts = raw.map(alertItemFromApi).toList(growable: false);
        _loadingAlerts = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingAlerts = false;
        _alertsError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingAlerts = false;
        _alertsError = 'Could not load alerts.';
      });
    }
  }

  Future<void> _loadHistory() async {
    if (!mounted) return;
    setState(() {
      _loadingHistory = true;
      _historyError = null;
    });
    try {
      final raw = await _api.fetchEvents();
      if (!mounted) return;
      setState(() {
        _history = raw.map(historyEntryFromApi).toList(growable: false);
        _loadingHistory = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingHistory = false;
        _historyError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingHistory = false;
        _historyError = 'Could not load activity history.';
      });
    }
  }

  Future<void> _loadRule(DeviceItem device) async {
    if (!mounted) return;
    setState(() {
      _loadingRule = true;
      _ruleError = null;
    });
    try {
      final data = await _api.fetchRule(device.id);
      if (!mounted) return;
      final rule = MonitoringRuleModel.fromJson(data);
      setState(() {
        _rule = rule;
        _apps = appsFromRule(rule);
        _loadingRule = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingRule = false;
        _ruleError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingRule = false;
        _ruleError = 'Could not load the monitoring rule.';
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Mutations
  // ---------------------------------------------------------------------------

  Future<void> _updateApps(
    List<MonitoredApp> updated, {
    bool throwOnFailure = false,
  }) async {
    final previousApps = _apps;
    final previousRule = _rule;
    setState(() => _apps = updated);

    final device = _primaryDevice;
    if (device == null) return;

    // Sensitivity is device-wide, so send whichever value the parent just
    // changed rather than assuming the first row holds it.
    final sensitivity = _changedSensitivity(previousApps, updated) ??
        _rule?.sensitivity ??
        Sensitivity.balanced;

    try {
      final data = await _api.updateRule(
        device.id,
        sensitivity: sensitivityToApi(sensitivity),
        monitoredPackages: packagesFromApps(updated),
        appControls: appControlsFromApps(updated),
      );
      if (!mounted) return;
      final rule = MonitoringRuleModel.fromJson(data);
      setState(() {
        _rule = rule;
        _apps = appsFromRule(rule);
        _ruleError = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _apps = previousApps;
        _rule = previousRule;
        _ruleError = error.message;
      });
      if (throwOnFailure) rethrow;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _apps = previousApps;
        _rule = previousRule;
        _ruleError = 'Could not save monitoring changes.';
      });
      if (throwOnFailure) rethrow;
    }
  }

  /// Returns the sensitivity the parent just changed, if any.
  Sensitivity? _changedSensitivity(
    List<MonitoredApp> before,
    List<MonitoredApp> after,
  ) {
    for (final app in after) {
      final previous = before
          .where((item) => item.name == app.name)
          .map((item) => item.sensitivity);
      if (previous.isEmpty) return app.sensitivity;
      if (previous.first != app.sensitivity) return app.sensitivity;
    }
    return null;
  }

  /// Marks one alert handled so it stops counting as "needs attention".
  Future<void> _resolveAlert(String id) async {
    final alertId = int.tryParse(id);
    if (alertId == null) return;
    await _api.resolveAlert(alertId);
    if (!mounted) return;
    await _loadAlerts();
  }

  Future<void> _revokeDevice(DeviceItem device) async {    try {
      await _api.revokeDevice(device.id);
      await _loadDevices();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _devicesError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _devicesError = 'Could not unlink that device.');
    }
  }

  Future<void> _finishAuth() async {
    await _loadProfile();
    if (!mounted) return;
    _go(_Screen.devices);
  }

  Future<void> _toggleMonitoringForFamily(bool enabled) async {
    await _api.setMonitoringEnabled(enabled);
    if (!mounted) return;
    await _loadDevices();
  }

  Future<void> _updateNotificationPrefs({
    required bool push,
    required bool summary,
    required String frequency,
  }) async {
    final data = await _api.updateProfile(
      pushNotificationsEnabled: push,
      emailSummaryEnabled: summary,
      emailSummaryFrequency: frequency,
    );
    if (!mounted) return;
    setState(() => _profile = data);
  }

  Future<void> _deleteAccount(String password) async {
    await _api.deleteAccount(password);
    if (!mounted) return;
    setState(() {
      _devices = const [];
      _alerts = const [];
      _history = const [];
      _rule = null;
      _apps = initialApps();
      _profile = null;
      _devicesError = null;
      _alertsError = null;
      _historyError = null;
      _ruleError = null;
    });
    _go(_Screen.welcome);
  }

  void _signOut() {
    _api.clearSession();
    setState(() {
      _devices = const [];
      _alerts = const [];
      _history = const [];
      _rule = null;
      _apps = initialApps();
      _profile = null;
      _devicesError = null;
      _alertsError = null;
      _historyError = null;
      _ruleError = null;
    });
    _go(_Screen.welcome);
  }

  void _openAlert(String id) {
    if (id.isEmpty) return;
    _selectedAlertId = id;
    _go(_Screen.alertDetail);
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.pageBackground,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth > 500;
          Widget content = AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: _screenTransition,
            child: KeyedSubtree(
              key: ValueKey(_screen),
              child: _buildScreen(),
            ),
          );
          if (!wide) return content;
          return Center(
            child: Container(
              width: 390,
              height: constraints.maxHeight - 48,
              margin: const EdgeInsets.symmetric(vertical: 24),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: context.colors.cardBackground,
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [AppShadows.phoneFrame],
              ),
              child: content,
            ),
          );
        },
      ),
    );
  }

  Widget _screenTransition(Widget child, Animation<double> animation) {
    final offset = Tween<Offset>(
      begin: const Offset(0.05, 0.07),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(position: offset, child: child),
    );
  }

  Widget _buildScreen() {
    if (_restoringSession) return const _SplashScreen();

    switch (_screen) {
      case _Screen.childProfiles:
        return ChildProfilesScreen(
          service: ChildProfileService(token: _api.accessToken),
          onBack: () => _go(_paired ? _Screen.dashboard : _Screen.devices),
        );

      case _Screen.welcome:
        return WelcomeScreen(
          onGetStarted: () => _go(_Screen.signup),
          onLogin: () => _go(_Screen.login),
        );

      case _Screen.login:
        return _SimpleBackShell(
          onBack: () => _go(_Screen.welcome),
          child: LoginScreen(
            api: _api,
            onSubmit: _finishAuth,
            onSignUp: () => _go(_Screen.signup),
            onForgotPassword: () => _go(_Screen.forgotPassword),
          ),
        );

      case _Screen.signup:
        return _SimpleBackShell(
          onBack: () => _go(_Screen.welcome),
          child: SignupScreen(
            api: _api,
            onSubmit: _finishAuth,
            onLogin: () => _go(_Screen.login),
            onTerms: () {
              _referrer = _Screen.signup;
              _go(_Screen.legalTermsOfService);
            },
            onPrivacy: () {
              _referrer = _Screen.signup;
              _go(_Screen.legalPrivacyPolicy);
            },
          ),
        );

      case _Screen.devices:
        return DevicesScreen(
          devices: _devices,
          loading: _loadingDevices,
          error: _devicesError,
          onAddDevice: () => _go(_Screen.pairing),
          onChildProfiles: () => _go(_Screen.childProfiles),
          onDashboard: () => _go(_Screen.dashboard),
          onRevoke: _revokeDevice,
          onRefresh: _loadDevices,
          onBack: _signOut,
        );

      case _Screen.dashboard:
        return DashboardScreen(
          paired: _paired,
          deviceCount: _devices.length,
          onlineDevices: _devices.where((device) => device.isOnline).length,
          alertCount: _alertsToday,
          deviceName: _primaryDevice?.name,
          deviceLastSeen: _primaryDevice?.lastSeenLabel,
          lastSyncLabel: _lastSyncLabel,
          offline: _syncStatus.isOffline,
          onRefresh: _refreshAll,
          activity: _history,
          onAddDevice: () => _go(_Screen.pairing),
          onDevices: () => _go(_Screen.devices),
          onChildProfiles: () => _go(_Screen.childProfiles),
          onMonitoring: () => _go(_Screen.monitoring),
          onAlerts: () => _go(_Screen.alerts),
          onHistory: () => _go(_Screen.history),
          onSettings: () => _go(_Screen.settings),
        );

      case _Screen.alerts:
        return AlertsScreen(
          alerts: _alerts,
          loading: _loadingAlerts,
          error: _alertsError,
          onRefresh: _loadAlerts,
          onSelectAlert: _openAlert,
          onBack: () => _go(_Screen.dashboard),
        );

      case _Screen.alertDetail:
        final match = _alerts.where((alert) => alert.id == _selectedAlertId);
        if (match.isEmpty) {
          return AlertsScreen(
            alerts: _alerts,
            loading: _loadingAlerts,
            error: _alertsError,
            onRefresh: _loadAlerts,
            onSelectAlert: _openAlert,
            onBack: () => _go(_Screen.dashboard),
          );
        }
        final alert = match.first;
        return AlertDetailScreen(
          alert: alert,
          onResolve: () => _resolveAlert(alert.id),
          onBack: () => _go(_Screen.alerts),
        );

      case _Screen.history:
        return HistoryScreen(
          history: _history,
          loading: _loadingHistory,
          error: _historyError,
          onRefresh: _loadHistory,
          onSelectAlert: (id) {
            final hasAlert = _alerts.any((alert) => alert.id == id);
            if (hasAlert) {
              _openAlert(id);
            } else {
              _go(_Screen.alerts);
            }
          },
          onBack: () => _go(_Screen.dashboard),
        );

      case _Screen.monitoring:
        return MonitoringScreen(
          apps: _apps,
          loading: _loadingRule,
          error: _ruleError,
          ruleVersion: _rule?.version,
          ruleSynced: _rule != null && !_rule!.needsAcknowledgement,
          controlExplanations: _rule?.controlExplanations ?? const <String>[],
          onRefresh: () async {
            final device = _primaryDevice;
            if (device != null) await _loadRule(device);
          },
          onAppsChange: _updateApps,
          onSelectApp: (name) {
            _selectedAppName = name;
            _go(_Screen.appDetail);
          },
          onBack: () => _go(_Screen.dashboard),
        );

      case _Screen.appDetail:
        final app = _apps.firstWhere(
          (item) => item.name == _selectedAppName,
          orElse: () => _apps.isEmpty ? initialApps().first : _apps.first,
        );
        return AppDetailScreen(
          app: app,
          onChange: (updated) async {
            await _updateApps(
              _apps.map((item) => item.name == updated.name ? updated : item).toList(),
              throwOnFailure: true,
            );
          },
          onBack: () => _go(_Screen.monitoring),
        );

      case _Screen.settings:
        return SettingsScreen(
          paired: _paired,
          userName: _userName,
          userEmail: _userEmail,
          deviceLabel: _deviceLabel,
          onDevices: () => _go(_Screen.settingsDevices),
          onChildProfiles: () => _go(_Screen.childProfiles),
          onNotifications: () => _go(_Screen.settingsNotifications),
          onPrivacy: () => _go(_Screen.settingsPrivacy),
          onProfile: () => _go(_Screen.profile),
          onTerms: () {
            _referrer = _Screen.settings;
            _go(_Screen.legalTermsOfService);
          },
          onPrivacyPolicy: () {
            _referrer = _Screen.settings;
            _go(_Screen.legalPrivacyPolicy);
          },
          onSecurity: () => _go(_Screen.security),
          onSignOut: _signOut,
          onBack: () => _go(_Screen.dashboard),
        );

      case _Screen.settingsDevices:
        return SettingsDevicesScreen(
          devices: _devices,
          loading: _loadingDevices,
          error: _devicesError,
          onRefresh: _loadDevices,
          onManage: () => _go(_Screen.devices),
          onAddDevice: () => _go(_Screen.pairing),
          onBack: () => _go(_Screen.settings),
        );

      case _Screen.settingsNotifications:
        return NotificationSettingsScreen(
          pushEnabled: _profile?['push_notifications_enabled'] != false,
          emailSummariesEnabled: _profile?['email_summary_enabled'] != false,
          emailSummaryFrequency:
              (_profile?['email_summary_frequency'] as String?) ?? 'daily',
          onChange: _updateNotificationPrefs,
          onBack: () => _go(_Screen.settings),
        );

      case _Screen.settingsPrivacy:
        return PrivacySettingsScreen(
          paused: _devices.isNotEmpty &&
              _devices.every((device) => !device.monitoringEnabled),
          canPause: _devices.isNotEmpty && !_loadingDevices,
          onToggleMonitoring: _toggleMonitoringForFamily,
          onDeleteAccount: _deleteAccount,
          onBack: () => _go(_Screen.settings),
        );

      case _Screen.pairing:
        return PairingScreen(
          api: _api,
          onSuccess: () async {
            await _loadDevices();
            if (!mounted) return;
            _go(_Screen.pairingSuccess);
          },
          onExpired: () => _go(_Screen.pairingFailed),
          onBack: () => _go(_Screen.devices),
        );

      case _Screen.pairingSuccess:
        return PairingSuccessScreen(
          onDashboard: () => _go(_Screen.dashboard),
          onAddAnotherChild: () => _go(_Screen.pairing),
        );

      case _Screen.pairingFailed:
        return PairingFailedScreen(
          onTryAgain: () => _go(_Screen.pairing),
          onDevices: () => _go(_Screen.devices),
        );

      case _Screen.forgotPassword:
        return _SimpleBackShell(
          onBack: () => _go(_Screen.login),
          child: ForgotPasswordScreen(
            api: _api,
            onBack: () => _go(_Screen.login),
          ),
        );

      case _Screen.legalPrivacyPolicy:
        return _SimpleBackShell(
          onBack: () => _go(_referrer),
          child: LegalScreen(
            title: 'Privacy Policy',
            updated: 'September 2026',
            sections: privacyPolicySections,
            onBack: () => _go(_referrer),
          ),
        );

      case _Screen.legalTermsOfService:
        return _SimpleBackShell(
          onBack: () => _go(_referrer),
          child: LegalScreen(
            title: 'Terms of Service',
            updated: 'September 2026',
            sections: termsOfServiceSections,
            onBack: () => _go(_referrer),
          ),
        );

      case _Screen.profile:
        return ProfileScreen(
          api: _api,
          initialName: (_profile?['name'] as String?),
          initialEmail: _userEmail,
          onBack: () => _go(_Screen.settings),
        );

      case _Screen.security:
        return SecurityScreen(
          api: _api,
          onBack: () => _go(_Screen.settings),
        );
    }
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            'assets/images/guardianlens_logo.png',
            width: 96,
            height: 96,
          ),
          SizedBox(height: 24),
          Text(
            'GuardianLens',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: context.colors.textPrimary,
            ),
          ),
          SizedBox(height: 20),
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ],
      ),
    );
  }
}

class _SimpleBackShell extends StatelessWidget {
  const _SimpleBackShell({required this.onBack, required this.child});

  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          top: 24,
          left: 24,
          child: InkWell(
            onTap: onBack,
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(Icons.arrow_back, size: 20, color: context.colors.textSecondary),
            ),
          ),
        ),
      ],
    );
  }
}
