import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Pure Omni logomark rendered directly from the official 1200×1200 SVG path.
/// Automatically reacts to the active theme's brand/accent color.
class OmniLogo extends StatelessWidget {
  final double size;
  final Color? color;

  const OmniLogo({super.key, this.size = 32, this.color});

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? context.colors.brand;
    return Semantics(
      label: 'Omni',
      image: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _OmniLogomarkPainter(effectiveColor),
      ),
    );
  }
}

class _OmniLogomarkPainter extends CustomPainter {
  final Color color;
  _OmniLogomarkPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 1200.0;
    canvas.save();
    canvas.scale(scale, scale);

    final path = ui.Path()
      ..fillType = ui.PathFillType.evenOdd
      // Outer superellipse
      ..moveTo(600.001, 0)
      ..cubicTo(268.631, 0, 0.003, 150, 0.003, 600)
      ..cubicTo(0.003, 1050, 268.631, 1200, 600.001, 1200)
      ..cubicTo(931.370, 1200, 1199.997, 1050.001, 1199.997, 600)
      ..cubicTo(1199.997, 150, 931.370, 0, 600.001, 0)
      ..close()
      // Inner crescent aperture
      ..moveTo(992.508, 857.922)
      ..cubicTo(977.955, 884.286, 948.240, 898.388, 918.438, 894.059)
      ..cubicTo(564.270, 842.614, 359.466, 639.278, 306.093, 281.950)
      ..cubicTo(301.658, 252.254, 315.452, 222.380, 341.746, 207.888)
      ..cubicTo(414.803, 167.620, 503.862, 150.719, 600.000, 150.719)
      ..cubicTo(848.129, 150.719, 1049.278, 263.040, 1049.278, 599.999)
      ..cubicTo(1049.278, 707.766, 1028.637, 792.466, 992.507, 857.921)
      ..close();

    final paint = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OmniLogomarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
