import 'package:flutter/material.dart';

import '../theme.dart';
import 'profile_screen.dart';

import '../data/mock_data.dart';
import '../models/faq.dart';
import '../widgets/brand_logo.dart';
import '../widgets/card_widget.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.onBack});

  final VoidCallback onBack;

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
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      children: [
        Row(
          children: [
            Material(
              color: const Color(0xFFF0EEF7),
              shape: const CircleBorder(),
              child: InkWell(
                onTap: onBack,
                customBorder: const CircleBorder(),
                child: const SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.person_outline,
                    size: 20,
                    color: Color(0xFF777483),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(child: _SettingsTitle()),
          ],
        ),
        const SizedBox(height: 20),
        const _SectionHeader(title: 'Profile'),
        const SizedBox(height: 10),
        CardWidget(
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: Color(0xFF0757C9),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    child.avatarInitials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Age ${child.age} · Protected by GuardianLens',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF777483),
                      ),
                    ),
                  ],
                ),
              ),
              const _StatusPill(
                label: 'Active',
                foreground: Color(0xFF1D9E75),
                background: Color(0xFFD7F2E5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _SectionHeader(title: 'Connected parent'),
        const SizedBox(height: 10),
        CardWidget(
          child: Row(
            children: [
              const _SettingsIcon(
                icon: Icons.groups_outlined,
                background: Color(0xFFE8F2FC),
                foreground: Color(0xFF378ADD),
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.parentName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Text(
                      'Your guardian and trusted adult',
                      style: TextStyle(fontSize: 11, color: Color(0xFF777483)),
                    ),
                  ],
                ),
              ),
              _StatusPill(
                label: '● ${child.connectionStatus}',
                foreground: const Color(0xFF1D9E75),
                background: const Color(0xFFD7F2E5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _SectionHeader(title: 'Protection and privacy'),
        const SizedBox(height: 10),
        CardWidget(
          child: Column(
            children: [
              const _PrivacyItem(
                icon: Icons.visibility_outlined,
                title: 'What GuardianLens monitors',
                description: 'GuardianLens looks out for inappropriate videos, hurtful language, and risky websites in the apps your parent selected.',
              ),
              const SizedBox(height: 14),
              const _PrivacyItem(
                icon: Icons.smartphone,
                title: 'Stays on your device',
                description: 'Screen analysis happens right on your device. Screen images are never uploaded or shared with anyone.',
              ),
              const SizedBox(height: 14),
              const _PrivacyItem(
                icon: Icons.lock_outline,
                title: 'Why monitoring is active',
                description: 'Your parent turned on GuardianLens to help keep your time online safe and positive. Only they can change these settings.',
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0EEF7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 16,
                      color: Color(0xFF1D9E75),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Monitoring permission',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _StatusPill(
                      label: 'Granted',
                      foreground: Color(0xFF1D9E75),
                      background: Color(0xFFD7F2E5),
                    ),
                  ],
                ),
              ),
            ],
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
          child: Column(
            children: [
              const _SupportRow(
                icon: Icons.mail_outline,
                label: 'Email us: support@guardianlens.example',
              ),
              const SizedBox(height: 14),
              const _SupportRow(
                icon: Icons.chat_bubble_outline,
                label: 'Visit the help center',
              ),
              const SizedBox(height: 12),
              Row(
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
                icon: Icons.person_outline,
                title: 'My profile',
                subtitle: 'View your child profile',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (profileContext) => ChildProfileScreen(
                        onBack: () => Navigator.of(profileContext).pop(),
                        onSettings: () => Navigator.of(profileContext).pop(),
                      ),
                    ),
                  );
                },
              ),
              const Divider(height: 1),
              _SettingAction(
                icon: Icons.notifications_outlined,
                title: 'Notifications',
                subtitle: 'Manage safety notifications',
                onTap: () => _showInfo(
                  context,
                  title: 'Notifications',
                  message:
                      'Your parent controls which alerts are enabled. '
                      'When something is flagged, you will see a warning on this '
                      'device right away.',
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
                      'Frames are classified on this device. Only frames '
                      'found to be unsafe are sent to your parent — never audio '
                      'or continuous video.',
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
    );
  }
}

class _SettingsTitle extends StatelessWidget {
  const _SettingsTitle();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            BrandLogo(),
            SizedBox(width: 8),
            Text(
              'GuardianLens',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF8D8A99),
              ),
            ),
          ],
        ),
        SizedBox(height: 2),
        Text(
          'Settings',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.04,
          ),
        ),
      ],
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.foreground,
    required this.background,
  });

  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: foreground,
        ),
      ),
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

class _SupportRow extends StatelessWidget {
  const _SupportRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: const Color(0xFF378ADD)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        const Icon(Icons.chevron_right, size: 15, color: Color(0xFFC2BFCD)),
      ],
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

class ChildSettingsScreen extends StatelessWidget {
  const ChildSettingsScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('My profile'),
            subtitle: const Text('View your child profile'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (profileContext) => ChildProfileScreen(
                    onBack: () => Navigator.of(profileContext).pop(),
                    onSettings: () => Navigator.of(profileContext).pop(),
                  ),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Notifications'),
            subtitle: const Text('Manage safety notifications'),
            onTap: () => SettingsScreen._showInfo(
              context,
              title: 'Notifications',
              message:
                  'Your parent controls which alerts are enabled. '
                  'When something is flagged, you will see a warning on this '
                  'device right away.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('Appearance'),
            subtitle: const Text('Light or dark theme'),
            onTap: () => SettingsScreen._showAppearanceDialog(context),
          ),
          ListTile(
            leading: const Icon(Icons.security_outlined),
            title: const Text('Safety & Privacy'),
            subtitle: const Text('Learn how GuardianLens protects you'),
            onTap: () => SettingsScreen._showInfo(
              context,
              title: 'Safety & Privacy',
              message:
                  'Frames are classified on this device. Only frames '
                  'found to be unsafe are sent to your parent — never audio '
                  'or continuous video.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About GuardianLens'),
            subtitle: const Text('Version 1.0.0'),
            onTap: () => SettingsScreen._showInfo(
              context,
              title: 'About GuardianLens',
              message:
                  'GuardianLens 1.0.0. On-device moderation with '
                  'parent oversight, built to keep your device safer.',
            ),
          ),
        ],
      ),
    );
  }
}
