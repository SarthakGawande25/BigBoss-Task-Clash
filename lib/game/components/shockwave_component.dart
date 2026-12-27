import 'dart:math' as math;
import 'package:flutter/material.dart';

class ShockwaveFx {
  final double x;
  final double y;
  final double maxRadius;
  final Color color;
  double age = 0;
  final double duration = 0.56;

  ShockwaveFx({
    required this.x,
    required this.y,
    required this.maxRadius,
    required this.color,
  });

  bool get done => age >= duration;

  void update(double dt) => age += dt;

  void render(Canvas canvas) {
    final t = (age / duration).clamp(0.0, 1.0);
    final eased = 1.0 - math.pow(1.0 - t, 3).toDouble();
    final center = Offset(x, y);

    // Expanding translucent blast fill
    final fillR = maxRadius * eased;
    canvas.drawCircle(
      center,
      fillR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: (1 - t) * 0.22),
            color.withValues(alpha: (1 - t) * 0.35),
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.72, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: math.max(1, fillR))),
    );

    // Primary thick neon sonic wave
    canvas.drawCircle(
      center,
      fillR,
      Paint()
        ..color = Colors.white.withValues(alpha: (1 - t) * 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, 9.0 * (1 - t)),
    );

    // Secondary tinted wave trailing slightly behind
    final innerR = maxRadius * (eased * 0.78);
    if (innerR > 4) {
      canvas.drawCircle(
        center,
        innerR,
        Paint()
          ..color = color.withValues(alpha: (1 - t) * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, 5.5 * (1 - t)),
      );
    }

    // Crisp outer gold sound arcs
    final arcPaint = Paint()
      ..color = const Color(0xFFFFE566).withValues(alpha: (1 - t) * 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, 4.0 * (1 - t))
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 4; i++) {
      final start = i * (math.pi / 2) + t * 0.7;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: math.max(2, fillR * 0.92)),
        start,
        0.72,
        false,
        arcPaint,
      );
    }

    // Stylized bouncing microphone drop glyph near center at start
    if (t < 0.72) {
      final mt = (t / 0.72).clamp(0.0, 1.0);
      final dropAlpha = 1.0 - mt * mt;
      final bounce = -math.sin(mt * math.pi * 2.0).abs() * 14.0 * (1.0 - mt);
      canvas.save();
      canvas.translate(x, y + bounce);
      canvas.rotate(-0.35 + mt * 1.4);
      final scale = 1.25 - mt * 0.3;
      canvas.scale(scale);
      // Mic handle
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-3.5, 2, 7, 15),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xFF1D1230).withValues(alpha: dropAlpha),
      );
      // Gold mic head
      canvas.drawCircle(
        const Offset(0, -3),
        8.5,
        Paint()..color = const Color(0xFFFFD84D).withValues(alpha: dropAlpha),
      );
      canvas.drawCircle(
        const Offset(0, -3),
        8.5,
        Paint()
          ..color = Colors.white.withValues(alpha: dropAlpha * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      // Grill line
      canvas.drawLine(
        const Offset(-7, -3),
        const Offset(7, -3),
        Paint()
          ..color = const Color(0xFF5C3A00).withValues(alpha: dropAlpha * 0.8)
          ..strokeWidth = 1.6,
      );
      canvas.restore();
    }
  }
}
