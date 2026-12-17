import 'package:flutter/material.dart';

/// A rounded white card with an optional tap handler, mirroring the
/// `Card` component from the reference `ui.tsx`.
class CardWidget extends StatelessWidget {
  const CardWidget({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.color,
    this.border,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final widget = Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: border,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F373264),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(color: Colors.transparent, child: child),
    );

    if (onTap == null) return widget;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: widget,
    );
  }
}

/// A section header with a title and an optional action button, mirroring
/// the `SectionHeader` component from the reference `ui.tsx`.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF252523),
          ),
        ),
        if (action != null && onAction != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              action!,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF378ADD),
              ),
            ),
          ),
      ],
    );
  }
}
