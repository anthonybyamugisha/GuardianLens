import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/fields.dart';

class PairingSuccessScreen extends StatelessWidget {
  PairingSuccessScreen({
    super.key,
    required this.onDashboard,
    this.onAddAnotherChild,
  });

  final VoidCallback onDashboard;
  final VoidCallback? onAddAnotherChild;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(28, 72, 28, 32),
        child: Column(
          children: [
            SizedBox(height: 56),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: context.colors.softGreenSurface,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check_circle, color: AppColors.successGreen, size: 34),
            ),
            SizedBox(height: 28),
            Text(
              'Child connected!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.04,
                color: context.colors.textPrimary,
              ),
            ),
            SizedBox(height: 12),
            Text(
              'Your child\u2019s device is now linked to your dashboard. Monitoring starts as soon as it is enabled.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.6, color: context.colors.textSecondary),
            ),
            SizedBox(height: 24),
            PrimaryButton(
              label: 'Go to dashboard',
              icon: Icons.arrow_forward,
              onPressed: onDashboard,
            ),
            if (onAddAnotherChild != null) ...[
              SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onAddAnotherChild,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    padding: EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: context.colors.blueChipBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(Icons.person_add_alt_1_outlined, size: 17),
                  label: Text(
                    'Add Another Child',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
            SizedBox(height: 16),
            Text(
              'Privacy settings are on by default',
              style: TextStyle(fontSize: 11, color: context.colors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class PairingFailedScreen extends StatelessWidget {
  PairingFailedScreen({
    super.key,
    required this.onTryAgain,
    required this.onDevices,
  });

  final VoidCallback onTryAgain;
  final VoidCallback onDevices;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(28, 72, 28, 32),
        child: Column(
          children: [
            SizedBox(height: 56),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: context.colors.redSurface,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.cancel, color: AppColors.dangerRedLight, size: 34),
            ),
            SizedBox(height: 28),
            Text(
              'Pairing didn\u2019t finish',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.04,
                color: context.colors.textPrimary,
              ),
            ),
            SizedBox(height: 12),
            Text(
              'This code has expired or wasn\u2019t recognized. Generate a new one and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.6, color: context.colors.textSecondary),
            ),
            SizedBox(height: 24),
            PrimaryButton(
              label: 'Try again',
              icon: Icons.refresh,
              onPressed: onTryAgain,
            ),
            SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: onDevices,
                style: TextButton.styleFrom(
                  backgroundColor: context.colors.buttonGrey,
                  foregroundColor: AppColors.primaryBlue,
                  padding: EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('Back to children', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
