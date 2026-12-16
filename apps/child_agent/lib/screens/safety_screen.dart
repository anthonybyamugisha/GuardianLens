import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models/safety_notification.dart';
import '../widgets/app_icon.dart';
import '../widgets/brand_logo.dart';
import '../widgets/card_widget.dart';
import '../widgets/severity_badge.dart';

class SafetyScreen extends StatelessWidget {
  const SafetyScreen({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onBack,
  });

  final SafetyNotification? selected;
  final ValueChanged<SafetyNotification?> onSelect;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    if (selected != null) {
      return _SafetyNote(notification: selected!, onBack: () => onSelect(null));
    }

    if (safetyNotifications.isEmpty) {
      return const _AllClearScreen();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SafetyTitle(title: 'Safety'),
          const SizedBox(height: 8),
          const Text(
            'Here you can see friendly notes from GuardianLens when something worth a second look came up.',
            style: TextStyle(
              fontSize: 12,
              color: Color(0xFF777483),
              height: 1.6,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.separated(
              itemCount: safetyNotifications.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final notification = safetyNotifications[index];
                return _NotificationCard(
                  notification: notification,
                  onTap: () => onSelect(notification),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyNote extends StatelessWidget {
  const _SafetyNote({required this.notification, required this.onBack});

  final SafetyNotification notification;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final severityLabel = switch (notification.severity) {
      'high' => 'High',
      'medium' => 'Medium',
      'low' => 'Low',
      _ => null,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _BackButton(onPressed: onBack, label: 'Back to safety list'),
              const SizedBox(width: 12),
              const Expanded(
                child: _SafetyTitle(title: 'Safety note', fontSize: 20),
              ),
            ],
          ),
          const SizedBox(height: 20),
          CardWidget(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: hexColor(notification.severityBg),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: AppIcon(app: notification.icon, size: 18),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            notification.app,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${notification.category} · ${notification.date}, ${notification.time}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF8D8A99),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (severityLabel != null)
                      SeverityBadge(
                        label: severityLabel,
                        color: hexColor(notification.severityColor),
                        bg: hexColor(notification.severityBg),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  notification.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  notification.explanation,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF777483),
                    height: 1.7,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          CardWidget(
            color: const Color(0xFFE8F2FC),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lightbulb_outline,
                    size: 16,
                    color: Color(0xFF0757C9),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'A positive next step',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0757C9),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notification.nextStep,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF575563),
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F1F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Only this short safety note was created. Your screen content, photos, and messages were never saved or shared.',
              style: TextStyle(
                fontSize: 11,
                color: Color(0xFF777483),
                height: 1.6,
              ),
            ),
          ),
          const Spacer(),
          _PrimaryButton(onPressed: onBack),
        ],
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final SafetyNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final severityLabel = switch (notification.severity) {
      'high' => 'High',
      'medium' => 'Medium',
      'low' => 'Low',
      _ => null,
    };

    return CardWidget(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: hexColor(notification.severityBg),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(
                Icons.notifications_none,
                size: 16,
                color: hexColor(notification.severityColor),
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
                    Expanded(
                      child: Text(
                        notification.app,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${notification.date}, ${notification.time}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF8D8A99),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  notification.title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  notification.explanation,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF777483),
                    height: 1.6,
                  ),
                ),
                if (severityLabel != null) ...[
                  const SizedBox(height: 8),
                  SeverityBadge(
                    label: severityLabel,
                    color: hexColor(notification.severityColor),
                    bg: hexColor(notification.severityBg),
                  ),
                ],
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 4, left: 6),
            child: Icon(
              Icons.chevron_right,
              size: 16,
              color: Color(0xFFC2BFCD),
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyTitle extends StatelessWidget {
  const _SafetyTitle({required this.title, this.fontSize = 26});

  final String title;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const BrandLogo(),
            const SizedBox(width: 8),
            const Text(
              'GuardianLens',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF8D8A99),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          title,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.04,
          ),
        ),
      ],
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed, required this.label});

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Material(
        color: const Color(0xFFF0EEF7),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: const SizedBox(
            width: 36,
            height: 36,
            child: Icon(Icons.chevron_left, size: 20, color: Color(0xFF777483)),
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0757C9),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text(
          'Got it',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _AllClearScreen extends StatelessWidget {
  const _AllClearScreen();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: Color(0xFFE7F5EE),
              child: Icon(
                Icons.shield_outlined,
                size: 30,
                color: Color(0xFF1D9E75),
              ),
            ),
            SizedBox(height: 24),
            Text(
              'All clear!',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.04,
              ),
            ),
            SizedBox(height: 12),
            Text(
              'No safety concerns have been detected. Keep enjoying your device!',
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF777483),
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
