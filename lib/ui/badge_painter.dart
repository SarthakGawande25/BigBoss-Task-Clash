import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/fighter_profile.dart';
import '../models/game_config.dart';

/// Shared procedural vector renderer for contestant circular badges.
/// Used both in the Flame arena and the Flutter character selector screen
/// so every badge matches seamlessly with zero external asset files.
void paintFighterBadge(
  Canvas canvas, {
  required Offset center,
  required double radius,
  required FighterProfile profile,
  required TeamSide team,
  bool showInnerShine = true,
}) {
  // Base team disc
  final bgPaint = Paint()
    ..shader = RadialGradient(
      center: const Alignment(-0.25, -0.35),
      radius: 1.15,
      colors: [
        Color.lerp(team.primary, Colors.white, 0.25)!,
        team.primary,
        team.dark,
      ],
      stops: const [0.0, 0.55, 1.0],
    ).createShader(Rect.fromCircle(center: center, radius: radius));
  canvas.drawCircle(center, radius, bgPaint);

  // Inner dark studio medallion behind portrait
  final innerR = radius * 0.80;
  final innerPaint = Paint()
    ..shader = RadialGradient(
      center: const Alignment(0, -0.3),
      radius: 1.0,
      colors: [
        Color.lerp(const Color(0xFF28134A), profile.accent, 0.25)!,
        const Color(0xFF120824),
      ],
    ).createShader(Rect.fromCircle(center: center, radius: innerR));
  canvas.drawCircle(center, innerR, innerPaint);

  // Clip portrait inside inner medallion
  canvas.save();
  canvas.clipPath(
    Path()..addOval(Rect.fromCircle(center: center, radius: innerR)),
  );

  // Shoulders / jacket
  final shoulderRect = Rect.fromCenter(
    center: Offset(center.dx, center.dy + radius * 0.62),
    width: radius * 1.18,
    height: radius * 0.66,
  );
  canvas.drawOval(
    shoulderRect,
    Paint()..color = Color.lerp(team.dark, team.primary, 0.45)!,
  );

  // Stylized collar V in accent gold/white
  final collarPath = Path()
    ..moveTo(center.dx - radius * 0.20, center.dy + radius * 0.34)
    ..lineTo(center.dx, center.dy + radius * 0.60)
    ..lineTo(center.dx + radius * 0.20, center.dy + radius * 0.34)
    ..close();
  canvas.drawPath(collarPath, Paint()..color = profile.accent);

  // Head
  final headCenter = Offset(center.dx, center.dy - radius * 0.01);
  final headR = radius * 0.34;
  canvas.drawCircle(
    headCenter,
    headR,
    Paint()..color = profile.skinTone,
  );

  // Hair base
  final hairPaint = Paint()..color = profile.hairColor;
  final hairPath = Path()
    ..addArc(
      Rect.fromCircle(
        center: Offset(headCenter.dx, headCenter.dy - headR * 0.14),
        radius: headR * 1.08,
      ),
      math.pi * 0.95,
      math.pi * 1.10,
    )
    ..close();
  canvas.drawPath(hairPath, hairPaint);

  // Subtle smile / confident smirk
  final mouthPaint = Paint()
    ..color = const Color(0xFF4A251B)
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.2, radius * 0.06)
    ..strokeCap = StrokeCap.round;
  canvas.drawArc(
    Rect.fromCenter(
      center: Offset(headCenter.dx, headCenter.dy + headR * 0.28),
      width: headR * 0.56,
      height: headR * 0.36,
    ),
    0.15,
    math.pi - 0.3,
    false,
    mouthPaint,
  );

  // Character-specific signature accessory
  switch (profile.avatarStyle) {
    case AvatarStyle.captainCrown:
      _drawEyes(canvas, headCenter, headR);
      final crown = Path()
        ..moveTo(headCenter.dx - headR * 0.72, headCenter.dy - headR * 0.76)
        ..lineTo(headCenter.dx - headR * 0.85, headCenter.dy - headR * 1.48)
        ..lineTo(headCenter.dx - headR * 0.28, headCenter.dy - headR * 1.04)
        ..lineTo(headCenter.dx, headCenter.dy - headR * 1.62)
        ..lineTo(headCenter.dx + headR * 0.28, headCenter.dy - headR * 1.04)
        ..lineTo(headCenter.dx + headR * 0.85, headCenter.dy - headR * 1.48)
        ..lineTo(headCenter.dx + headR * 0.72, headCenter.dy - headR * 0.76)
        ..close();
      canvas.drawPath(crown, Paint()..color = profile.accent);
      canvas.drawPath(
        crown,
        Paint()
          ..color = const Color(0xFF7A4E00)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.8, radius * 0.03),
      );
      break;

    case AvatarStyle.dramaShades:
      // Glam cat-eye sunglasses + little gold earring dots
      final shadePaint = Paint()..color = const Color(0xFF14091E);
      final rimPaint = Paint()
        ..color = profile.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, radius * 0.045);
      final leftL = Rect.fromCenter(
        center: Offset(headCenter.dx - headR * 0.38, headCenter.dy - headR * 0.04),
        width: headR * 0.62,
        height: headR * 0.42,
      );
      final rightL = Rect.fromCenter(
        center: Offset(headCenter.dx + headR * 0.38, headCenter.dy - headR * 0.04),
        width: headR * 0.62,
        height: headR * 0.42,
      );
      canvas.drawOval(leftL, shadePaint);
      canvas.drawOval(rightL, shadePaint);
      canvas.drawOval(leftL, rimPaint);
      canvas.drawOval(rightL, rimPaint);
      canvas.drawLine(
        Offset(headCenter.dx - headR * 0.08, headCenter.dy - headR * 0.06),
        Offset(headCenter.dx + headR * 0.08, headCenter.dy - headR * 0.06),
        rimPaint,
      );
      // Glint lines on shades
      final glint = Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..strokeWidth = math.max(0.9, radius * 0.03)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(leftL.left + leftL.width * 0.25, leftL.top + leftL.height * 0.22),
        Offset(leftL.left + leftL.width * 0.45, leftL.bottom - leftL.height * 0.25),
        glint,
      );
      canvas.drawCircle(
        Offset(headCenter.dx - headR * 0.98, headCenter.dy + headR * 0.32),
        headR * 0.14,
        Paint()..color = profile.accent,
      );
      canvas.drawCircle(
        Offset(headCenter.dx + headR * 0.98, headCenter.dy + headR * 0.32),
        headR * 0.14,
        Paint()..color = profile.accent,
      );
      break;

    case AvatarStyle.tankHeadband:
      _drawEyes(canvas, headCenter, headR, fierce: true);
      // Bold athletic headband
      final band = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(headCenter.dx, headCenter.dy - headR * 0.56),
          width: headR * 2.1,
          height: headR * 0.42,
        ),
        Radius.circular(headR * 0.2),
      );
      canvas.drawRRect(band, Paint()..color = profile.accent);
      // Center emblem stripe
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(headCenter.dx, headCenter.dy - headR * 0.56),
          width: headR * 0.34,
          height: headR * 0.42,
        ),
        Paint()..color = Colors.white,
      );
      break;

    case AvatarStyle.sprinterVisor:
      // Glowing neon visor across eyes
      final visor = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(headCenter.dx, headCenter.dy - headR * 0.04),
          width: headR * 1.65,
          height: headR * 0.44,
        ),
        Radius.circular(headR * 0.22),
      );
      canvas.drawRRect(
        visor,
        Paint()
          ..shader = LinearGradient(
            colors: [
              profile.accent,
              Colors.white,
              profile.accent,
            ],
          ).createShader(visor.outerRect),
      );
      canvas.drawRRect(
        visor,
        Paint()
          ..color = const Color(0xFF063829)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, radius * 0.04),
      );
      break;

    case AvatarStyle.strategistSpecs:
      _drawEyes(canvas, headCenter, headR);
      final specPaint = Paint()
        ..color = profile.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, radius * 0.055);
      canvas.drawCircle(
        Offset(headCenter.dx - headR * 0.36, headCenter.dy - headR * 0.02),
        headR * 0.28,
        specPaint,
      );
      canvas.drawCircle(
        Offset(headCenter.dx + headR * 0.36, headCenter.dy - headR * 0.02),
        headR * 0.28,
        specPaint,
      );
      canvas.drawLine(
        Offset(headCenter.dx - headR * 0.08, headCenter.dy - headR * 0.02),
        Offset(headCenter.dx + headR * 0.08, headCenter.dy - headR * 0.02),
        specPaint,
      );
      break;

    case AvatarStyle.showstopperStar:
      // Star-shaped party shades
      _drawStar(
        canvas,
        Offset(headCenter.dx - headR * 0.36, headCenter.dy - headR * 0.02),
        headR * 0.34,
        profile.accent,
      );
      _drawStar(
        canvas,
        Offset(headCenter.dx + headR * 0.36, headCenter.dy - headR * 0.02),
        headR * 0.34,
        profile.accent,
      );
      break;
  }

  canvas.restore();

  // Crisp gold/team rim rings
  canvas.drawCircle(
    center,
    innerR,
    Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, radius * 0.045),
  );
  canvas.drawCircle(
    center,
    radius - radius * 0.05,
    Paint()
      ..color = team.glow.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, radius * 0.09),
  );

  // Subtle top glossy arc
  if (showInnerShine) {
    final shinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, radius * 0.07)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.88),
      -math.pi * 0.78,
      math.pi * 0.56,
      false,
      shinePaint,
    );
  }
}

void _drawEyes(Canvas canvas, Offset headCenter, double headR,
    {bool fierce = false}) {
  final eyePaint = Paint()..color = const Color(0xFF1A0F22);
  canvas.drawCircle(
    Offset(headCenter.dx - headR * 0.34, headCenter.dy - headR * 0.03),
    headR * 0.11,
    eyePaint,
  );
  canvas.drawCircle(
    Offset(headCenter.dx + headR * 0.34, headCenter.dy - headR * 0.03),
    headR * 0.11,
    eyePaint,
  );
  if (fierce) {
    final brow = Paint()
      ..color = const Color(0xFF1A0F22)
      ..strokeWidth = math.max(1.2, headR * 0.12)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(headCenter.dx - headR * 0.56, headCenter.dy - headR * 0.28),
      Offset(headCenter.dx - headR * 0.14, headCenter.dy - headR * 0.16),
      brow,
    );
    canvas.drawLine(
      Offset(headCenter.dx + headR * 0.56, headCenter.dy - headR * 0.28),
      Offset(headCenter.dx + headR * 0.14, headCenter.dy - headR * 0.16),
      brow,
    );
  }
}

void _drawStar(Canvas canvas, Offset center, double outerR, Color color) {
  final path = Path();
  const points = 5;
  final innerR = outerR * 0.45;
  for (int i = 0; i < points * 2; i++) {
    final r = i.isEven ? outerR : innerR;
    final angle = -math.pi / 2 + i * math.pi / points;
    final pt = Offset(
      center.dx + math.cos(angle) * r,
      center.dy + math.sin(angle) * r,
    );
    if (i == 0) {
      path.moveTo(pt.dx, pt.dy);
    } else {
      path.lineTo(pt.dx, pt.dy);
    }
  }
  path.close();
  canvas.drawPath(path, Paint()..color = color);
  canvas.drawPath(
    path,
    Paint()
      ..color = const Color(0xFF422100)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.7, outerR * 0.12),
  );
}

/// CustomPainter for rendering the iconic stylized reality-TV eye emblem.
class StudioEyePainter extends CustomPainter {
  final double phase;
  const StudioEyePainter({this.phase = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final w = size.width;
    final h = size.height;

    // Soft outer gold aura
    final auraPaint = Paint()
      ..color = const Color(0xFFFFB72B).withValues(alpha: 0.22 + 0.08 * math.sin(phase * 2))
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.22);
    canvas.drawOval(Rect.fromCenter(center: c, width: w * 0.96, height: h * 0.72), auraPaint);

    // Eye outer almond path
    final eyePath = Path()
      ..moveTo(c.dx - w * 0.47, c.dy)
      ..quadraticBezierTo(c.dx, c.dy - h * 0.62, c.dx + w * 0.47, c.dy)
      ..quadraticBezierTo(c.dx, c.dy + h * 0.62, c.dx - w * 0.47, c.dy)
      ..close();

    // Dark iris background fill
    canvas.drawPath(
      eyePath,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF3E116E), Color(0xFF130628)],
        ).createShader(Rect.fromCenter(center: c, width: w, height: h)),
    );

    canvas.save();
    canvas.clipPath(eyePath);

    // Iris rings
    final irisR = h * 0.34;
    canvas.drawCircle(
      c,
      irisR * 1.18,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFE066), Color(0xFFFF6D1F), Color(0xFFB31048)],
          stops: [0.25, 0.7, 1.0],
        ).createShader(Rect.fromCircle(center: c, radius: irisR * 1.18)),
    );

    // Radial iris rays
    final rayPaint = Paint()
      ..color = const Color(0xFFFFF4B8).withValues(alpha: 0.35)
      ..strokeWidth = 1.2;
    for (int i = 0; i < 16; i++) {
      final a = phase * 0.3 + i * math.pi / 8;
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * irisR * 0.45, c.dy + math.sin(a) * irisR * 0.45),
        Offset(c.dx + math.cos(a) * irisR * 1.08, c.dy + math.sin(a) * irisR * 1.08),
        rayPaint,
      );
    }

    // Pupil
    canvas.drawCircle(c, irisR * 0.48, Paint()..color = const Color(0xFF0A0318));
    // Studio highlight
    canvas.drawCircle(
      Offset(c.dx - irisR * 0.24, c.dy - irisR * 0.22),
      irisR * 0.19,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.drawCircle(
      Offset(c.dx + irisR * 0.26, c.dy + irisR * 0.18),
      irisR * 0.08,
      Paint()..color = const Color(0xFF33E8FF).withValues(alpha: 0.8),
    );

    canvas.restore();

    // Gleaming gold rim
    canvas.drawPath(
      eyePath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF0A6), Color(0xFFFFB020), Color(0xFFE06410), Color(0xFFFFE57F)],
        ).createShader(Rect.fromCenter(center: c, width: w, height: h))
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, h * 0.09)
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant StudioEyePainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class FighterBadgePainter extends CustomPainter {
  final FighterProfile profile;
  final TeamSide team;

  const FighterBadgePainter({
    required this.profile,
    required this.team,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    paintFighterBadge(
      canvas,
      center: c,
      radius: math.min(size.width, size.height) / 2,
      profile: profile,
      team: team,
    );
  }

  @override
  bool shouldRepaint(covariant FighterBadgePainter oldDelegate) =>
      oldDelegate.profile.id != profile.id || oldDelegate.team != team;
}
