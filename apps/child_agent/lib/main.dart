import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/safety_notification.dart';
import 'screens/home_screen.dart';
import 'screens/safety_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/setup_flow.dart';
import 'widgets/warning_overlay.dart';

void main() {
  runApp(const GuardianLensChildApp());
}

class GuardianLensChildApp extends StatelessWidget {
  const GuardianLensChildApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GuardianLens',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F2FA),
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF0757C9),
          secondary: Color(0xFF1D9E75),
          surface: Color(0xFFFBFAFF),
          background: Color(0xFFF4F2FA),
        ),
      ),
      home: const AppEntry(),
    );
  }
}

/// Checks whether onboarding has been completed before and shows either the
/// SetupFlow or the main app shell.
class AppEntry extends StatefulWidget {
  const AppEntry({super.key});

  @override
  State<AppEntry> createState() => _AppEntryState();
}

class _AppEntryState extends State<AppEntry> {
  bool _setupComplete = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _checkSetupComplete();
  }

  Future<void> _checkSetupComplete() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _setupComplete = prefs.getBool('is_setup_complete') ?? false;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_setupComplete) {
      return SetupFlow(onComplete: _markSetupComplete);
    }
    return const ChildAppShell();
  }

  Future<void> _markSetupComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_setup_complete', true);
    if (mounted) {
      setState(() => _setupComplete = true);
    }
  }
}

/// Main app shell with bottom navigation (Home, Safety, Settings).
class ChildAppShell extends StatefulWidget {
  const ChildAppShell({super.key});

  @override
  State<ChildAppShell> createState() => _ChildAppShellState();
}

class _ChildAppShellState extends State<ChildAppShell> {
  int _selectedIndex = 0;
  SafetyNotification? _selectedNotification;
  bool _showWarning = false;

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
      _selectedNotification = null;
    });
  }

  void _triggerWarning() {
    setState(() => _showWarning = true);
  }

  void _openNotification(SafetyNotification notification) {
    setState(() {
      _selectedIndex = 1;
      _selectedNotification = notification;
    });
  }

  Widget _buildScreen() {
    switch (_selectedIndex) {
      case 0:
        return HomeScreen(
          onOpenSafety: () => _onItemTapped(1),
          onOpenNotification: _openNotification,
          onTriggerWarning: _triggerWarning,
        );
      case 1:
        return SafetyScreen(
          selected: _selectedNotification,
          onSelect: (notification) =>
              setState(() => _selectedNotification = notification),
          onBack: () => _onItemTapped(0),
        );
      case 2:
        return SettingsScreen(onBack: () => _onItemTapped(0));
      default:
        return HomeScreen(
          onOpenSafety: () => _onItemTapped(1),
          onOpenNotification: _openNotification,
          onTriggerWarning: _triggerWarning,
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
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Column(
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
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                12,
                                16,
                                16,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  _NavItem(
                                    label: 'Home',
                                    icon: Icons.home,
                                    active: _selectedIndex == 0,
                                    onTap: () => _onItemTapped(0),
                                  ),
                                  _NavItem(
                                    label: 'Safety',
                                    icon: Icons.shield_outlined,
                                    active: _selectedIndex == 1,
                                    onTap: () => _onItemTapped(1),
                                  ),
                                  _NavItem(
                                    label: 'Settings',
                                    icon: Icons.settings,
                                    active: _selectedIndex == 2,
                                    onTap: () => _onItemTapped(2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_showWarning)
                      WarningOverlay(
                        onDismiss: () => setState(() => _showWarning = false),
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
