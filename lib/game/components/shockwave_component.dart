import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/fighter_profile.dart';
import 'arena_background.dart';

class ShockwaveFx {
  final double x;
  final double y;
  final double maxRadius;
  final Color color;
  final SpecialPower kind;
  final double angle;
  double age = 0;
  final double duration;

  ShockwaveFx({
    required this.x,
    required this.y,
    required this.maxRadius,
    required this.color,
    this.kind = SpecialPower.bassDrop,
    this.angle = 0,
    this.duration = 0.58,
  });

  bool get done => age >= duration;

  void update(double dt) => age += dt;

  void render(Canvas canvas) {
    final t = (age / duration).clamp(0.0, 1.0);
    final eased = 1.0 - math.pow(1.0 - t, 3).toDouble();

    canvas.save();
    canvas.scale(1.0, ArenaRenderer.perspectiveY);
    final center = Offset(x, y);

    if (kind == SpecialPower.roastWave || kind == SpecialPower.sniperSnap) {
      final r = maxRadius * eased;
      final spread = kind == SpecialPower.sniperSnap ? 0.45 : 0.95;
      final rect = Rect.fromCircle(center: center, radius: math.max(2, r));
      canvas.drawArc(rect, angle - spread / 2, spread, true,
          Paint()..color = color.withValues(alpha: (1 - t) * 0.36));
      canvas.drawArc(
        rect,
        angle - spread / 2,
        spread,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: (1 - t) * 0.95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, 9.0 * (1 - t))
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
      return;
    }

    if (kind == SpecialPower.magnetCharm || kind == SpecialPower.trophyFlare) {
      final r = t < 0.48
          ? maxRadius * (1.0 - (t / 0.48) * 0.62)
          : maxRadius * (0.38 + ((t - 0.48) / 0.52) * 0.68);
      final ringColor = t < 0.48 ? const Color(0xFF42E8FF) : color;
      canvas.drawCircle(center, math.max(2, r),
          Paint()..color = ringColor.withValues(alpha: (1 - t * 0.8) * 0.28));
      for (int i = 0; i < 4; i++) {
        final a = i * (math.pi / 2) + t * 5.6;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: math.max(2, r)),
          a,
          0.95,
          false,
          Paint()
            ..color = Colors.white.withValues(alpha: (1 - t) * 0.92)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, 6.2 * (1 - t))
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.restore();
      return;
    }

    final fillR = maxRadius * eased;
    final isMega = kind == SpecialPower.dripNova ||
        kind == SpecialPower.puneStorm ||
        kind == SpecialPower.ironBhai ||
        kind == SpecialPower.divaFlash ||
        kind == SpecialPower.shayariFreeze ||
        kind == SpecialPower.rocketBarrage;

    canvas.drawCircle(
      center,
      fillR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: (1 - t) * (isMega ? 0.34 : 0.24)),
            color.withValues(alpha: (1 - t) * 0.40),
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.72, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: math.max(1, fillR))),
    );

    canvas.drawCircle(
      center,
      fillR,
      Paint()
        ..color = Colors.white.withValues(alpha: (1 - t) * 0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, (isMega ? 13.0 : 8.5) * (1 - t)),
    );

    final innerR = maxRadius * (eased * 0.74);
    if (innerR > 4) {
      canvas.drawCircle(
        center,
        innerR,
        Paint()
          ..color = color.withValues(alpha: (1 - t) * 0.90)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, (isMega ? 8.0 : 5.5) * (1 - t)),
      );
    }

    if (kind == SpecialPower.clutchEmp || kind == SpecialPower.shayariFreeze) {
      final boltPaint = Paint()
        ..color = color.withValues(alpha: (1 - t) * 0.95)
        ..strokeWidth = math.max(1.0, 3.2 * (1 - t))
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
    } else if (kind == SpecialPower.systummSlam || kind == SpecialPower.ironBhai) {
      final crackPaint = Paint()
        ..color = const Color(0xFFFFD84D).withValues(alpha: (1 - t) * 0.92)
        ..strokeWidth = math.max(1.5, 4.4 * (1 - t))
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 8; i++) {
        final a = i * (math.pi / 4);
        canvas.drawLine(
          Offset(x + math.cos(a) * 14, y + math.sin(a) * 14),
          Offset(x + math.cos(a) * fillR, y + math.sin(a) * fillR),
          crackPaint,
        );
      }
    }

    canvas.restore();
  }
}
