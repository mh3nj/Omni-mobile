import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Elevated card surface with animated press scale micro-interaction,
/// subtle border gradients, and soft elevation shadows.
class OmniCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final Color? color;
  final Border? border;

  const OmniCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius,
    this.color,
    this.border,
  });

  @override
  State<OmniCard> createState() => _OmniCardState();
}

class _OmniCardState extends State<OmniCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = widget.borderRadius ?? BorderRadius.circular(16);
    final cardColor = widget.color ?? c.surface;

    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: radius,
        border: widget.border ?? Border.all(color: c.border.withValues(alpha: 0.8), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.25 : 0.04),
            blurRadius: _isPressed ? 4 : 12,
            offset: Offset(0, _isPressed ? 2 : 4),
          ),
        ],
      ),
      child: widget.child,
    );

    if (widget.onTap == null) return content;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: content,
      ),
    );
  }
}
