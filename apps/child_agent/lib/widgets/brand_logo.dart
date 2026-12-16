import 'package:flutter/material.dart';

/// Displays the GuardianLens logo image bundled in the app assets.
///
/// Mirrors the `BrandLogo` component from the reference `ui.tsx` in the
/// childapp-UI React repo.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = BrandLogoSize.compact});

  /// Logo size variant.
  final BrandLogoSize size;

  @override
  Widget build(BuildContext context) {
    final double width;
    final double height;

    switch (size) {
      case BrandLogoSize.hero:
        width = 330;
        height = 72;
      case BrandLogoSize.small:
        width = 130;
        height = 16;
      case BrandLogoSize.compact:
        width = 58;
        height = 7;
    }

    return SizedBox(
      width: width,
      height: height,
      child: Image.asset(
        'assets/images/WhatsApp_Image_2026-12-14_at_10.30.01_PM.png',
        fit: BoxFit.contain,
        width: width,
        height: height,
      ),
    );
  }
}

/// Size variants for the brand logo.
enum BrandLogoSize { hero, small, compact }