import 'package:flutter/material.dart';

import '../theme.dart';
import 'profile_screen.dart';

class ChildSettingsScreen extends StatelessWidget {
  const ChildSettingsScreen({
    super.key,
    required this.onBack,
  });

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
                  title: Text(
                    switch (mode) {
                      ThemeMode.system => 'System',
                      ThemeMode.light => 'Light',
                      ThemeMode.dark => 'Dark',
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.pageBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 15),
              child: Row(
                children: [
                  IconButton(
                    onPressed: onBack,
                    icon: Icon(
                      Icons.arrow_back,
                      color: colors.textSecondary,
                    ),
                  ),
                  Text(
                    'Settings',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _SettingTile(
                    icon: Icons.person_outline,
                    title: 'My profile',
                    subtitle: 'View your child profile',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ChildProfileScreen(
                            onBack: () => Navigator.of(context).pop(),
                            onSettings: () => Navigator.of(context).pop(),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),

                  _SettingTile(
                    icon: Icons.notifications_outlined,
                    title: 'Notifications',
                    subtitle: 'Manage safety notifications',
                    onTap: () => _showInfo(
                      context,
                      title: 'Notifications',
                      message: 'Your parent controls which alerts are enabled. '
                          'When something is flagged, you will see a warning on this '
                          'device right away.',
                    ),
                  ),
                  const SizedBox(height: 10),

                  _SettingTile(
                    icon: Icons.dark_mode_outlined,
                    title: 'Appearance',
                    subtitle: 'Light or dark theme',
                    onTap: () => _showAppearanceDialog(context),
                  ),
                  const SizedBox(height: 10),

                  _SettingTile(
                    icon: Icons.security_outlined,
                    title: 'Safety & Privacy',
                    subtitle: 'Learn how GuardianLens protects you',
                    onTap: () => _showInfo(
                      context,
                      title: 'Safety & Privacy',
                      message: 'Frames are classified on this device. Only frames '
                          'found to be unsafe are sent to your parent — never audio '
                          'or continuous video.',
                    ),
                  ),
                  const SizedBox(height: 10),

                  _SettingTile(
                    icon: Icons.info_outline,
                    title: 'About GuardianLens',
                    subtitle: 'Version 1.0.0',
                    onTap: () => _showInfo(
                      context,
                      title: 'About GuardianLens',
                      message: 'GuardianLens 1.0.0. On-device moderation with '
                          'parent oversight, built to keep your device safer.',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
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
    final colors = context.colors;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: colors.borderSubtle,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: AppColors.primaryBlue,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: colors.chevronGrey,
            ),
          ],
        ),
      ),
    );
  }
}
