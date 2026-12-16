import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models/monitored_app.dart';
import '../models/safety_notification.dart';
import '../theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/brand_logo.dart';
import '../widgets/card_widget.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onOpenSafety,
    required this.onOpenNotification,
    required this.onTriggerWarning,
    this.latestNotification,
  });

  final VoidCallback onOpenSafety;
  final ValueChanged<SafetyNotification> onOpenNotification;
  final VoidCallback onTriggerWarning;
  final SafetyNotification? latestNotification;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Row(
                children: [
                  const BrandLogo(),
                  const SizedBox(width: 6),
                  Text(
                    'GuardianLens',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppPalette.light.textFaint,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              GestureDetector(
                onTap: onTriggerWarning,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryBlue,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      child.avatarInitials,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Hello, ${child.name}!',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              color: Color(0xFF252523),
              letterSpacing: -0.04,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.primaryBlue,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -32,
                  top: -40,
                  child: Container(
                    width: 128,
                    height: 128,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "You're Protected",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.75),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Monitoring is active and running quietly.',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'GuardianLens is watching out for you in the background. '
                                'Keep enjoying your device.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white.withValues(alpha: 0.75),
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.shield_outlined,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: onOpenSafety,
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primaryBlue,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('View safety activity'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          CardWidget(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppPalette.light.softGreenSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Icon(Icons.wifi, color: Color(0xFF1D9E75), size: 20),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            child.deviceName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF252523),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppPalette.light.paleGreenBadge,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              '● Online',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1D9E75),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 11,
                            color: Color(0xFF777483),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Last synced ${child.lastSync}',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppPalette.light.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SectionHeader(title: 'Monitored apps', action: '3 of 4 active'),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.75,
            ),
            itemCount: monitoredApps.length,
            itemBuilder: (context, index) {
              return _AppTile(app: monitoredApps[index]);
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Your parents choose which apps GuardianLens keeps an eye on. '
            'These settings can only be changed by them.',
            style: TextStyle(
              fontSize: 10,
              color: AppPalette.light.textFaint,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          SectionHeader(
            title: 'Recent safety activity',
            action: 'View all',
            onAction: onOpenSafety,
          ),
          const SizedBox(height: 12),
          if (latestNotification != null) ...[
            CardWidget(
              onTap: () => onOpenNotification(latestNotification!),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: hexColor(latestNotification!.severityBg),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(
                        Icons.notifications,
                        size: 16,
                        color: hexColor(latestNotification!.severityColor),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              latestNotification!.app,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF252523),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${latestNotification!.date}, ${latestNotification!.time}',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppPalette.light.textFaint,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          latestNotification!.title,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppPalette.light.textSecondary,
                            height: 1.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: Color(0xFFC2BFCD),
                  ),
                ],
              ),
            ),
          ] else ...[
            CardWidget(
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppPalette.light.softGreenSurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.shield_outlined,
                        color: Color(0xFF1D9E75),
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'All clear!',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF252523),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'No safety concerns have been detected.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppPalette.light.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  const _AppTile({required this.app});

  final MonitoredApp app;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFFECEAF2)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: hexColor(app.iconBg),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(child: AppIcon(app: app.icon, size: 18)),
              ),
              const SizedBox(height: 4),
              Text(
                app.name,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF252523),
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: AppPalette.light.paleGreenBadge,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Watched',
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1D9E75),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
