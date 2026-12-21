import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The one reusable surface used everywhere a "chip", list row, or
/// small panel is needed — mirrors the web app's `.bodymap-chip` /
/// card conventions (neutral surface, subtle border, soft shadow,
/// slight lift on hover/press) so every screen reads consistently.
class OmniCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;

  const OmniCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = borderRadius ?? BorderRadius.circular(14);
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: radius,
        border: Border.all(color: c.border, width: 1),
      ),
      child: child,
    );

    if (onTap == null) return content;

    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: content,
      ),
    );
  }
}
