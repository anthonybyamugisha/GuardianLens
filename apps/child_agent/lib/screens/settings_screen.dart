import 'dart:async';

import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models/device_profile.dart';
import '../models/faq.dart';
import '../models/monitoring_rule.dart';
import '../services/api_client.dart';
import '../services/device_session.dart';
import '../services/rule_cache.dart';
import '../services/screen_capture.dart';
import '../theme.dart';
import '../widgets/card_widget.dart';
import '../widgets/child_screen_header.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.api, this.session, this.onUnpaired});

  /// When provided, the screen refreshes device and rule details from the
  /// backend. The default keeps the screen usable in isolation and tests.
  final ChildApiClient? api;
  final DeviceSession? session;
  final VoidCallback? onUnpaired;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const ScreenCapture _capture = ScreenCapture();
  static const Map<String, String> _knownApps = {
    'com.google.android.youtube': 'YouTube',
    'com.instagram.android': 'Instagram',
    'com.android.chrome': 'Chrome',
    'com.google.android.apps.photos': 'Photos',
    'com.snapchat.android': 'Snapchat',
    'com.zhiliaoapp.musically': 'TikTok',
    'com.facebook.katana': 'Facebook',
    'com.whatsapp': 'WhatsApp',
    'com.spotify.music': 'Spotify',
  };

  final RuleCache _ruleCache = RuleCache();

  DeviceProfile? _profile;
  MonitoringRule? _rule;
  bool _loading = false;
  bool _connected = false;
  bool _usingCachedRule = false;
  bool _unpairing = false;
  bool _deviceAdminActive = false;
  bool _uninstallBlocked = false;
  String? _error;

  bool get _hasBackend => widget.api != null && widget.session != null;

  @override
  void initState() {
    super.initState();
    if (_hasBackend) {
      _loading = true;
      unawaited(_load());
    }
    unawaited(_loadProtection());
  }

  Future<void> _loadProtection() async {
    final results = await Future.wait<bool>([
      _capture.isDeviceAdminActive(),
      _capture.isUninstallBlocked(),
    ]);
    if (!mounted) return;
    setState(() {
      _deviceAdminActive = results[0];
      _uninstallBlocked = results[1];
    });
  }

  Future<void> _enableRemovalProtection() async {
    var active = await _capture.isDeviceAdminActive();
    if (!active) {
      active = await _capture.activateDeviceAdmin();
    }
    if (active) {
      await _capture.setUninstallBlocked(true);
    }
    await _loadProtection();
    if (!mounted) return;
    _showInfo(
      context,
      title: 'Removal protection',
      message: active
          ? 'GuardianLens is protected from being removed while your parent monitors this device.'
          : 'Removal protection was not enabled. You can turn it on here at any time.',
    );
  }

  String get _protectionSubtitle {
    if (_uninstallBlocked) return 'Active — uninstall is blocked';
    if (_deviceAdminActive) {
      return 'Active — deactivate in Settings before uninstalling';
    }
    return 'Tap to protect GuardianLens from removal';
  }

  Future<void> _load() async {
    final api = widget.api;
    if (api == null || widget.session == null) return;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final profile = await api.fetchProfile();
      final rule = await api.fetchRule();
      await _ruleCache.save(rule.toJson());
      // Opening settings is a sign of life only while the parent has
      // monitoring turned on. A schedule pause is still an alive device and
      // reports a heartbeat so it does not trigger a false stopped alert.
      if (!rule.isPaused) {
        await api.sendHeartbeat();
      }
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _rule = rule;
        _loading = false;
        _connected = true;
        _usingCachedRule = false;
        _error = null;
      });
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _handleUnpaired();
        return;
      }
      await _fallBackToCache(error.message);
    } catch (_) {
      await _fallBackToCache('Could not refresh from GuardianLens.');
    }
  }

  Future<void> _fallBackToCache(String message) async {
    MonitoringRule? cached;
    try {
      final entry = await _ruleCache.load();
      if (entry != null) cached = MonitoringRule.fromJson(entry.payload);
    } catch (_) {
      cached = null;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _connected = false;
      _usingCachedRule = cached != null;
      _rule = cached ?? _rule;
      _error = message;
    });
  }

  Future<void> _handleUnpaired() async {
    if (_unpairing) return;
    _unpairing = true;
    final onUnpaired = widget.onUnpaired;
    if (onUnpaired != null) {
      onUnpaired();
    } else {
      await widget.session?.clear();
      await _ruleCache.clear();
      widget.api?.credential = null;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _connected = false;
      _error =
          'This device is no longer linked. Ask your parent for a new code.';
    });
  }

  String _friendlyPackage(String package) {
    final known = _knownApps[package];
    if (known != null) return known;
    final tail = package.split('.').last;
    if (tail.isEmpty) return package;
    return tail[0].toUpperCase() + tail.substring(1);
  }

  String _monitorDescription(MonitoringRule? rule) {
    if (rule == null) {
      return 'GuardianLens looks out for inappropriate videos, hurtful language, and risky websites in the apps your parent selected.';
    }
    if (rule.monitoredPackages.isEmpty) {
      return 'Your parent has not selected any apps yet. GuardianLens only checks the apps your parent chooses.';
    }
    final apps = rule.monitoredPackages.map(_friendlyPackage).join(', ');
    return 'GuardianLens checks $apps at ${rule.sensitivityLabel} sensitivity, '
        'about every ${rule.sampleIntervalSeconds} seconds. Screen images never leave this device.';
  }

  String _monitoringReason(MonitoringRule? rule) {
    if (rule != null && rule.isPaused) {
      return 'Your parent paused monitoring for this device. They can turn it back on from their app.';
    }
    return 'Your parent turned on GuardianLens to help keep your time online safe and positive. Only they can change these settings.';
  }

  String _lastSeenLabel(DateTime? time) {
    if (time == null) return 'Not checked in yet';
    String two(int value) => value.toString().padLeft(2, '0');
    return 'Last check-in ${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  String _platformLabel(String? platform) {
    switch (platform) {
      case 'android':
        return 'Android device';
      default:
        return platform == null || platform.isEmpty
            ? 'Paired device'
            : platform;
    }
  }

  static void _showInfo(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  static void _showAppearanceDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Appearance'),
        content: RadioGroup<ThemeMode>(
          groupValue: AppThemeMode.notifier.value,
          onChanged: (selected) {
            if (selected == null) return;
            AppThemeMode.set(selected);
            Navigator.of(dialogContext).pop();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in ThemeMode.values)
                RadioListTile<ThemeMode>(
                  value: mode,
                  title: Text(switch (mode) {
                    ThemeMode.system => 'System',
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                  }),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rule = _rule;
    final profile = _profile;
    final deviceName =
        profile?.name ?? widget.session?.deviceName ?? 'This device';
    final platform = profile?.platform ?? widget.session?.platform;
    final explanations = rule?.controlExplanations ?? const <String>[];

    return RefreshIndicator(
      onRefresh: _hasBackend ? _load : () async {},
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        children: [
          const ChildScreenHeader(title: 'Settings'),
          const SizedBox(height: 20),
          if (_hasBackend) ...[
            _ConnectionCard(
              deviceName: deviceName,
              platformLabel: _platformLabel(platform),
              loading: _loading,
              connected: _connected,
              usingCachedRule: _usingCachedRule,
              lastSeenLabel: _lastSeenLabel(profile?.lastSeenAt),
              error: _error,
              onRetry: _load,
            ),
            const SizedBox(height: 20),
          ],
          const _SectionHeader(title: 'Protection and privacy'),
          const SizedBox(height: 10),
          CardWidget(
            child: Column(
              children: [
                _PrivacyItem(
                  icon: Icons.visibility_outlined,
                  title: 'What GuardianLens monitors',
                  description: _monitorDescription(rule),
                ),
                const SizedBox(height: 14),
                const _PrivacyItem(
                  icon: Icons.smartphone,
                  title: 'Stays on your device',
                  description: 'Screen analysis happens right on your device. Screen images are never uploaded or shared with anyone.',
                ),
                const SizedBox(height: 14),
                _PrivacyItem(
                  icon: Icons.lock_outline,
                  title: 'Why monitoring is active',
                  description: _monitoringReason(rule),
                ),
                if (explanations.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _PrivacyItem(
                    icon: Icons.schedule,
                    title: 'App schedules and limits',
                    description: explanations.join('\n'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          CardWidget(
            padding: EdgeInsets.zero,
            child: _SettingAction(
              icon: Icons.shield_outlined,
              title: 'Removal protection',
              subtitle: _protectionSubtitle,
              onTap: _enableRemovalProtection,
            ),
          ),
          const SizedBox(height: 20),
          const _SectionHeader(title: 'Help and support'),
          const SizedBox(height: 10),
          ...faqs.map(
            (faq) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _FaqItem(faq: faq),
            ),
          ),
          CardWidget(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.help_outline,
                  size: 14,
                  color: Color(0xFF8D8A99),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Something urgent? Talk to a parent or another adult you trust first.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const _SectionHeader(title: 'App options'),
          const SizedBox(height: 10),
          CardWidget(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingAction(
                  icon: Icons.notifications_outlined,
                  title: 'Notifications',
                  subtitle: 'Manage safety notifications',
                  onTap: () => _showInfo(
                    context,
                    title: 'Notifications',
                    message:
                        'When GuardianLens flags something on this device, you '
                        'will see a warning right away.',
                  ),
                ),
                const Divider(height: 1),
                _SettingAction(
                  icon: Icons.dark_mode_outlined,
                  title: 'Appearance',
                  subtitle: 'Light or dark theme',
                  onTap: () => _showAppearanceDialog(context),
                ),
                const Divider(height: 1),
                _SettingAction(
                  icon: Icons.security_outlined,
                  title: 'Safety & Privacy',
                  subtitle: 'Learn how GuardianLens protects you',
                  onTap: () => _showInfo(
                    context,
                    title: 'Safety & Privacy',
                    message:
                        'Frames are checked on this device. If something is '
                        'flagged, GuardianLens sends your parent a short safety '
                        'report — never your screen, messages, or audio.',
                  ),
                ),
                const Divider(height: 1),
                _SettingAction(
                  icon: Icons.info_outline,
                  title: 'About GuardianLens',
                  subtitle: 'Version 1.0.0',
                  onTap: () => _showInfo(
                    context,
                    title: 'About GuardianLens',
                    message:
                        'GuardianLens 1.0.0. On-device moderation with '
                        'parent oversight, built to keep your device safer.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({
    required this.deviceName,
    required this.platformLabel,
    required this.loading,
    required this.connected,
    required this.usingCachedRule,
    required this.lastSeenLabel,
    required this.error,
    required this.onRetry,
  });

  final String deviceName;
  final String platformLabel;
  final bool loading;
  final bool connected;
  final bool usingCachedRule;
  final String lastSeenLabel;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final statusColor = connected
        ? AppColors.successGreen
        : loading
        ? AppColors.primaryBlue
        : AppColors.warningOrange;
    final statusTitle = loading
        ? 'Checking connection...'
        : connected
        ? 'Connected to your parent'
        : usingCachedRule
        ? 'Offline — showing saved settings'
        : 'Could not connect';
    final subtitle = loading
        ? 'Syncing this device with GuardianLens'
        : connected
        ? lastSeenLabel
        : error ?? 'We will keep trying automatically.';

    return CardWidget(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  connected
                      ? Icons.verified_user_outlined
                      : loading
                      ? Icons.sync
                      : Icons.cloud_off_outlined,
                  size: 18,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deviceName,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      platformLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF777483),
                      ),
                    ),
                  ],
                ),
              ),
              if (!loading)
                IconButton(
                  tooltip: 'Refresh connection',
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 18),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (loading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  connected
                      ? Icons.check_circle_outline
                      : Icons.sync_problem_outlined,
                  size: 14,
                  color: statusColor,
                ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  statusTitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11,
              height: 1.4,
              color: Color(0xFF777483),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );
  }
}

class _PrivacyItem extends StatelessWidget {
  const _PrivacyItem({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SettingsIcon(
          icon: icon,
          background: const Color(0xFFE8F2FC),
          foreground: const Color(0xFF378ADD),
          size: 32,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF777483),
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsIcon extends StatelessWidget {
  const _SettingsIcon({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.size,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(icon, size: size == 32 ? 15 : 18, color: foreground),
    );
  }
}

class _FaqItem extends StatefulWidget {
  const _FaqItem({required this.faq});

  final FAQ faq;

  @override
  State<_FaqItem> createState() => _FaqItemState();
}

class _FaqItemState extends State<_FaqItem> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFECEAF2)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _isOpen = !_isOpen),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.faq.question,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    _isOpen
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 16,
                    color: const Color(0xFF8D8A99),
                  ),
                ],
              ),
            ),
          ),
          if (_isOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.faq.answer,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF777483),
                    height: 1.6,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SettingAction extends StatelessWidget {
  const _SettingAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: const Color(0xFF0757C9)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right, color: Color(0xFFB8B4C5)),
    );
  }
}
