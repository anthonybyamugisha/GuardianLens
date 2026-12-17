import 'package:flutter/material.dart';

import '../theme.dart';

/// Full-screen warning shown when the on-device moderator detects
/// potentially inappropriate content.
///
/// Mirrors the `WarningOverlay` component from the reference `WarningOverlay.tsx`
/// in the childapp-UI React repo, using the shared GuardianLens primary blue.
class WarningOverlay extends StatelessWidget {
  const WarningOverlay({super.key, this.onDismiss});

  /// Called when the child acknowledges the warning. Defaults to popping the
  /// current dialog route when shown through [showWarningOverlay].
  final VoidCallback? onDismiss;

  void _dismiss(BuildContext context) {
    final dismiss = onDismiss;
    if (dismiss != null) {
      dismiss();
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primaryBlue,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                "Let's take a moment",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.04,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'GuardianLens noticed something on screen that might not be '
                "right for you. Don't worry - nothing was saved or shared.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Suggested next step',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Take a break and switch to something you enjoy, like a '
                      'game or a video you know well. If anything felt '
                      'uncomfortable, telling a parent always helps.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => _dismiss(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primaryBlue,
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows the full-screen [WarningOverlay] and completes when it is dismissed.
Future<void> showWarningOverlay(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const WarningOverlay(),
  );
}
