import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Paints the stylized, gender-neutral, front-facing body silhouette
/// used as the wayfinding figure for the Body tab. Every coordinate
/// here is ported 1:1 from the web app's `BodySilhouette.tsx` (which
/// was itself iteratively verified by rendering to PNG and inspecting
/// proportions before being finalized) — not redrawn from scratch, so
/// both apps show the same figure.
class BodySilhouettePainter extends CustomPainter {
  final Color fillA;
  final Color fillB;

  BodySilhouettePainter({required this.fillA, required this.fillB});

  static const double _localW = 300;
  static const double _localH = 700;

  void _rotated(Canvas canvas, Offset pivot, double degrees, void Function() draw) {
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(degrees * math.pi / 180);
    canvas.translate(-pivot.dx, -pivot.dy);
    draw();
    canvas.restore();
  }

  RRect _rrect(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  Path _torsoPath() {
    final p = Path();
    p.moveTo(100, 130);
    p.cubicTo(100, 117, 113, 109, 132, 107);
    p.lineTo(168, 107);
    p.cubicTo(187, 109, 200, 117, 200, 130);
    p.lineTo(203, 172);
    p.cubicTo(206, 205, 199, 238, 190, 262);
    p.cubicTo(198, 282, 200, 302, 194, 320);
    p.cubicTo(185, 331, 166, 338, 150, 338);
    p.cubicTo(134, 338, 115, 331, 106, 320);
    p.cubicTo(100, 302, 102, 282, 110, 262);
    p.cubicTo(101, 238, 94, 205, 97, 172);
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / _localW;
    final scaleY = size.height / _localH;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomRight,
        colors: [fillA, fillB],
      ).createShader(const Rect.fromLTWH(0, 0, _localW, _localH))
      ..style = PaintingStyle.fill;

    // Arms (drawn first, sit behind torso)
    _rotated(canvas, const Offset(94, 138), -10, () {
      canvas.drawRRect(_rrect(78, 128, 32, 330, 16), paint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(94, 466), width: 34, height: 42), paint);
    });
    _rotated(canvas, const Offset(206, 138), 10, () {
      canvas.drawRRect(_rrect(190, 128, 32, 330, 16), paint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(206, 466), width: 34, height: 42), paint);
    });

    // Legs
    canvas.drawRRect(_rrect(102, 334, 40, 326, 19), paint);
    canvas.drawRRect(_rrect(158, 334, 40, 326, 19), paint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(122, 654), width: 46, height: 26), paint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(178, 654), width: 46, height: 26), paint);

    // Torso
    canvas.drawPath(_torsoPath(), paint);

    // Neck
    canvas.drawRRect(_rrect(134, 94, 32, 26, 8), paint);

    // Head
    canvas.drawOval(Rect.fromCenter(center: const Offset(150, 62), width: 60, height: 72), paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant BodySilhouettePainter oldDelegate) {
    return oldDelegate.fillA != fillA || oldDelegate.fillB != fillB;
  }
}
