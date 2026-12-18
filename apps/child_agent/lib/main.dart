import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'screens/moderation_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/setup_flow.dart';
import 'services/api_client.dart';
import 'services/app_control_gate.dart';
import 'services/device_session.dart';
import 'services/event_queue.dart';
import 'services/rule_cache.dart';
import 'services/screen_capture.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppThemeMode.initialize();
  runApp(const GuardianLensChildApp());
}

class GuardianLensChildApp extends StatelessWidget {
  const GuardianLensChildApp({super.key, this.httpClient});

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
        home: ChildAppRoot(httpClient: httpClient),
      ),
    );
  }
}

/// Restores an existing pairing or shows setup before entering the child app.
class ChildAppRoot extends StatefulWidget {
  const ChildAppRoot({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<ChildAppRoot> createState() => _ChildAppRootState();
}

class _ChildAppRootState extends State<ChildAppRoot> {
  late final ChildApiClient _api = ChildApiClient(client: widget.httpClient);
  DeviceSession? _session;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final session = await DeviceSession.load();
    if (!mounted) return;

    _session = session;
    _api.credential = session?.credential;
    setState(() => _loading = false);
  }

  void _onCompleted() {
    _restore();
  }

  Future<void> _onUnpaired() async {
    // Leave nothing behind for the next child who pairs this installation.
    await EventQueue().clear();
    await RuleCache().clear();
    await AppControlGate().clear();
    await const ScreenCapture().clearMonitorData();
    await DeviceSession.clearStored();
    _api.credential = null;
    if (!mounted) return;
    setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final session = _session;
    if (session == null) {
      return SetupFlow(api: _api, onComplete: _onCompleted);
    }

    return ChildAppShell(
      api: _api,
      session: session,
      onUnpaired: () => unawaited(_onUnpaired()),
    );
  }
}

/// Child app shell with protection and settings tabs.
class ChildAppShell extends StatefulWidget {
  const ChildAppShell({
    super.key,
    required this.api,
    required this.session,
    required this.onUnpaired,
  });

  final ChildApiClient api;
  final DeviceSession session;
  final VoidCallback onUnpaired;

  @override
  State<ChildAppShell> createState() => _ChildAppShellState();
}

class _ChildAppShellState extends State<ChildAppShell> {
  int _selectedIndex = 0;

  Widget _buildScreen() {
    switch (_selectedIndex) {
      case 0:
        return ModerationScreen(
          api: widget.api,
          session: widget.session,
          onUnpaired: widget.onUnpaired,
        );
      case 1:
        return SettingsScreen(
          api: widget.api,
          session: widget.session,
          onUnpaired: widget.onUnpaired,
        );
      default:
        return ModerationScreen(
          api: widget.api,
          session: widget.session,
          onUnpaired: widget.onUnpaired,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F2FA),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final frameWidth = math.max(
            0.0,
            math.min(390.0, constraints.maxWidth - 40),
          );
          final frameHeight = math.max(760.0, constraints.maxHeight - 48);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Container(
                width: frameWidth,
                height: frameHeight,
                decoration: BoxDecoration(
                  color: const Color(0xFFFBFAFF),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A373264),
                      blurRadius: 45,
                      offset: Offset(0, 18),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Expanded(child: _buildScreen()),
                    Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Color(0xFFECEAF2)),
                        ),
                      ),
                      child: SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _NavItem(
                                label: 'Protection',
                                icon: Icons.shield_moon_outlined,
                                active: _selectedIndex == 0,
                                onTap: () => setState(() => _selectedIndex = 0),
                              ),
                              _NavItem(
                                label: 'Settings',
                                icon: Icons.settings,
                                active: _selectedIndex == 1,
                                onTap: () => setState(() => _selectedIndex = 1),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 17,
            color: active ? const Color(0xFF0757C9) : const Color(0xFF8D8A99),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: active ? const Color(0xFF0757C9) : const Color(0xFF8D8A99),
            ),
          ),
        ],
      ),
    );
  }
}
