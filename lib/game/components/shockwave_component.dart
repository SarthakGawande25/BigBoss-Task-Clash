import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/fighter_profile.dart';

class ShockwaveFx {
  final double x;
  final double y;
  final double maxRadius;
  final Color color;
  final SpecialPower kind;
  final double angle; // Used for directional cone waves (e.g., Roast Wave)
  double age = 0;
  final double duration;

  ShockwaveFx({
    required this.x,
    required this.y,
    required this.maxRadius,
    required this.color,
    this.kind = SpecialPower.bassDrop,
    this.angle = 0,
    this.duration = 0.56,
  });

  bool get done => age >= duration;

  void update(double dt) => age += dt;

  void render(Canvas canvas) {
    final t = (age / duration).clamp(0.0, 1.0);
    final eased = 1.0 - math.pow(1.0 - t, 3).toDouble();
    final center = Offset(x, y);

    if (kind == SpecialPower.roastWave) {
      // Directional forward sonic cone
      final r = maxRadius * eased;
      const spread = 0.92;
      final rect = Rect.fromCircle(center: center, radius: math.max(2, r));
      canvas.drawArc(
        rect,
        angle - spread / 2,
        spread,
        true,
        Paint()..color = color.withValues(alpha: (1 - t) * 0.34),
      );
      canvas.drawArc(
        rect,
        angle - spread / 2,
        spread,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: (1 - t) * 0.92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, 8.5 * (1 - t))
          ..strokeCap = StrokeCap.round,
      );
      if (r > 18) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: r * 0.68),
          angle - spread / 2,
          spread,
          false,
          Paint()
            ..color = color.withValues(alpha: (1 - t) * 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.2, 5.0 * (1 - t))
            ..strokeCap = StrokeCap.round,
        );
      }
      return;
    }

    if (kind == SpecialPower.magnetCharm) {
      // Swirling inward vortex then bright blast
      final r = t < 0.48
          ? maxRadius * (1.0 - (t / 0.48) * 0.62)
          : maxRadius * (0.38 + ((t - 0.48) / 0.52) * 0.68);
      final ringColor = t < 0.48 ? const Color(0xFF42E8FF) : const Color(0xFFFF72D0);
      canvas.drawCircle(
        center,
        math.max(2, r),
        Paint()
          ..color = ringColor.withValues(alpha: (1 - t * 0.8) * 0.25),
      );
      for (int i = 0; i < 4; i++) {
        final a = i * (math.pi / 2) + t * 5.2;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: math.max(2, r)),
          a,
          0.95,
          false,
          Paint()
            ..color = Colors.white.withValues(alpha: (1 - t) * 0.9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, 6.0 * (1 - t))
            ..strokeCap = StrokeCap.round,
        );
      }
      return;
    }

    // Radial shockwave variants
    final fillR = maxRadius * eased;
    canvas.drawCircle(
      center,
      fillR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: (1 - t) * 0.24),
            color.withValues(alpha: (1 - t) * 0.36),
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.72, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: math.max(1, fillR))),
    );

    // Primary thick neon wave
    canvas.drawCircle(
      center,
      fillR,
      Paint()
        ..color = Colors.white.withValues(alpha: (1 - t) * 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, (kind == SpecialPower.bassDrop ? 11.5 : 8.5) * (1 - t)),
    );

    // Secondary tinted wave
    final innerR = maxRadius * (eased * 0.76);
    if (innerR > 4) {
      canvas.drawCircle(
        center,
        innerR,
        Paint()
          ..color = color.withValues(alpha: (1 - t) * 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, 5.5 * (1 - t)),
      );
    }

    // Extra iconic arcs per special power
    if (kind == SpecialPower.clutchEmp) {
      // Electric jagged lightning bolts radiating out
      final boltPaint = Paint()
        ..color = const Color(0xFF66FFBA).withValues(alpha: (1 - t) * 0.95)
        ..strokeWidth = math.max(1.0, 3.0 * (1 - t))
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 8; i++) {
        final a = i * (math.pi / 4) + 0.2;
        final p1 = Offset(x + math.cos(a) * (fillR * 0.3), y + math.sin(a) * (fillR * 0.3));
        final midA = a + (i.isEven ? 0.16 : -0.16);
        final p2 = Offset(x + math.cos(midA) * (fillR * 0.62), y + math.sin(midA) * (fillR * 0.62));
        final p3 = Offset(x + math.cos(a) * (fillR * 0.96), y + math.sin(a) * (fillR * 0.96));
        canvas.drawLine(p1, p2, boltPaint);
        canvas.drawLine(p2, p3, boltPaint);
      }
    } else if (kind == SpecialPower.systummSlam) {
      // Seismic ground crack spokes
      final crackPaint = Paint()
        ..color = const Color(0xFFFFD84D).withValues(alpha: (1 - t) * 0.9)
        ..strokeWidth = math.max(1.5, 4.0 * (1 - t))
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 6; i++) {
        final a = i * (math.pi / 3);
        canvas.drawLine(
          Offset(x + math.cos(a) * 14, y + math.sin(a) * 14),
          Offset(x + math.cos(a) * fillR, y + math.sin(a) * fillR),
          crackPaint,
        );
      }
    }

    // Center bouncing mic silhouette for bass drop
    if (kind == SpecialPower.bassDrop && t < 0.72) {
      final mt = (t / 0.72).clamp(0.0, 1.0);
      final dropAlpha = 1.0 - mt * mt;
      final bounce = -math.sin(mt * math.pi * 2.0).abs() * 14.0 * (1.0 - mt);
      canvas.save();
      canvas.translate(x, y + bounce);
      canvas.rotate(-0.35 + mt * 1.4);
      canvas.scale(1.25 - mt * 0.3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-3.5, 2, 7, 15), const Radius.circular(3)),
        Paint()..color = const Color(0xFF1D1230).withValues(alpha: dropAlpha),
      );
      canvas.drawCircle(
        const Offset(0, -3),
        8.5,
        Paint()..color = const Color(0xFFFFD84D).withValues(alpha: dropAlpha),
      );
      canvas.restore();
    }
  }
}
