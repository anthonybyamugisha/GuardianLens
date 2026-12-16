import 'package:flutter/material.dart';

/// Maps monitored-app icon names to Flutter Icons, mirroring the
/// `AppIcon` component from the reference `ui.tsx`.
class AppIcon extends StatelessWidget {
  const AppIcon({super.key, required this.app, this.size = 18});

  /// One of 'video', 'message', 'globe', 'camera'.
  final String app;
  final double size;

  @override
  Widget build(BuildContext context) {
    final IconData iconData = _iconFor(app);
    return Icon(iconData, size: size);
  }

  static IconData _iconFor(String app) {
    switch (app) {
      case 'video':
        return Icons.videocam;
      case 'message':
        return Icons.message;
      case 'globe':
        return Icons.public;
      case 'camera':
        return Icons.camera_alt;
      default:
        return Icons.widgets;
    }
  }
}

/// Parses a hex colour string (e.g. '#D93030') into a Flutter [Color].
Color hexColor(String hexString) {
  final buffer = StringBuffer();
  if (hexString.length == 6 || hexString.length == 7) {
    buffer.write('ff');
  }
  buffer.write(hexString.replaceFirst('#', ''));
  return Color(int.parse(buffer.toString(), radix: 16));
}