import 'package:flutter/material.dart';

import '../theme.dart';
import 'brand_logo.dart';

/// Brand-caption screen header shared by child screens.
///
/// Matches the onboarding header language: compact brand logo with caption,
/// followed by a rounded, tightly tracked title.
class ChildScreenHeader extends StatelessWidget {
  const ChildScreenHeader({
    super.key,
    required this.title,
    this.caption = 'GuardianLens',
    this.leading,
    this.trailing,
  });

  final String title;
  final String caption;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const BrandLogo(),
                  const SizedBox(width: 8),
                  Text(
                    caption,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF8D8A99),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  letterSpacing: -0.04,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}
