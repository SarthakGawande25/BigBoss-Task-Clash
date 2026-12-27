import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/fighter_profile.dart';
import '../models/game_config.dart';

/// Shared procedural vector renderer for all 8 stylized contestant badges.
/// Zero external image files required.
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
        Color.lerp(const Color(0xFF28134A), profile.accent, 0.28)!,
        const Color(0xFF120824),
      ],
    ).createShader(Rect.fromCircle(center: center, radius: innerR));
  canvas.drawCircle(center, innerR, innerPaint);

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
    Paint()..color = Color.lerp(team.dark, profile.accent, 0.28)!,
  );

  // Collar / hoodie V trim
  final collarPath = Path()
    ..moveTo(center.dx - radius * 0.20, center.dy + radius * 0.34)
    ..lineTo(center.dx, center.dy + radius * 0.60)
    ..lineTo(center.dx + radius * 0.20, center.dy + radius * 0.34)
    ..close();
  canvas.drawPath(collarPath, Paint()..color = profile.accent);

  final headCenter = Offset(center.dx, center.dy - radius * 0.01);
  final headR = radius * 0.34;

  // Back hair / dreadlocks (drawn behind head for MC Stan)
  if (profile.avatarStyle == AvatarStyle.stanDreads) {
    final dreadPaint = Paint()
      ..color = profile.hairColor
      ..strokeWidth = math.max(2.2, headR * 0.24)
      ..strokeCap = StrokeCap.round;
    for (int i = -3; i <= 3; i++) {
      final dx = i * headR * 0.30;
      canvas.drawLine(
        Offset(headCenter.dx + dx * 0.85, headCenter.dy - headR * 0.45),
        Offset(headCenter.dx + dx * 1.25, headCenter.dy + headR * 1.05),
        dreadPaint,
      );
      // Gold/pink bead tips
      if (i.abs() >= 1) {
        canvas.drawCircle(
          Offset(headCenter.dx + dx * 1.22, headCenter.dy + headR * 0.86),
          math.max(1.0, headR * 0.11),
          Paint()..color = i.isEven ? const Color(0xFFFFD84D) : profile.accent,
        );
      }
    }
    // Iced chain necklace
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius * 0.44),
        width: radius * 0.68,
        height: radius * 0.36,
      ),
      0.15,
      math.pi - 0.30,
      false,
      Paint()
        ..color = const Color(0xFFEBF6FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, radius * 0.06),
    );
  }

  // Head
  canvas.drawCircle(headCenter, headR, Paint()..color = profile.skinTone);

  // Base hair cap (except beanie/cap/dreads which draw custom tops)
  if (profile.avatarStyle != AvatarStyle.stanDreads) {
    final hairPaint = Paint()..color = profile.hairColor;
    final hairPath = Path()
      ..addArc(
        Rect.fromCircle(
          center: Offset(headCenter.dx, headCenter.dy - headR * 0.14),
          radius: headR * 1.08,
        ),
        math.pi * 0.94,
        math.pi * 1.12,
      )
      ..close();
    canvas.drawPath(hairPath, hairPaint);
  }

  // Confident mouth / smirk
  final mouthPaint = Paint()
    ..color = const Color(0xFF4A251B)
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.2, radius * 0.055)
    ..strokeCap = StrokeCap.round;
  canvas.drawArc(
    Rect.fromCenter(
      center: Offset(headCenter.dx, headCenter.dy + headR * 0.28),
      width: headR * 0.56,
      height: headR * 0.34,
    ),
    0.15,
    math.pi - 0.30,
    false,
    mouthPaint,
  );

  // Character-specific stylized features
  switch (profile.avatarStyle) {
    case AvatarStyle.scoutHeadset:
      // Focused eyes + neon pro-gamer headset & mic boom
      _drawEyes(canvas, headCenter, headR, fierce: true);
      final hsBand = Paint()
        ..color = const Color(0xFF1F262E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, headR * 0.26);
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(headCenter.dx, headCenter.dy - headR * 0.08),
          radius: headR * 1.16,
        ),
        math.pi * 1.02,
        math.pi * 0.96,
        false,
        hsBand,
      );
      // Ear cups with neon green LED ring
      for (final side in [-1.0, 1.0]) {
        final cup = Rect.fromCenter(
          center: Offset(headCenter.dx + side * headR * 1.04, headCenter.dy + headR * 0.04),
          width: headR * 0.42,
          height: headR * 0.72,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(cup, Radius.circular(headR * 0.16)),
          Paint()..color = const Color(0xFF1B2028),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(cup, Radius.circular(headR * 0.16)),
          Paint()
            ..color = profile.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, headR * 0.10),
        );
      }
      // Boom mic to chin
      canvas.drawLine(
        Offset(headCenter.dx - headR * 0.95, headCenter.dy + headR * 0.22),
        Offset(headCenter.dx - headR * 0.25, headCenter.dy + headR * 0.56),
        Paint()
          ..color = const Color(0xFF1F262E)
          ..strokeWidth = math.max(1.2, headR * 0.12)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(headCenter.dx - headR * 0.25, headCenter.dy + headR * 0.56),
        math.max(1.2, headR * 0.12),
        Paint()..color = profile.accent,
      );
      break;

    case AvatarStyle.stanDreads:
      // Top dreads tuft + oversized drip shades
      for (int i = -2; i <= 2; i++) {
        final dx = i * headR * 0.30;
        canvas.drawLine(
          Offset(headCenter.dx + dx * 0.65, headCenter.dy - headR * 0.95),
          Offset(headCenter.dx + dx * 1.05, headCenter.dy - headR * 0.42),
          Paint()
            ..color = profile.hairColor
            ..strokeWidth = math.max(2.2, headR * 0.26)
            ..strokeCap = StrokeCap.round,
        );
      }
      _drawSunglasses(canvas, headCenter, headR, rimColor: profile.accent);
      // Tiny diamond pendant
      final d = Path()
        ..moveTo(center.dx, center.dy + radius * 0.52)
        ..lineTo(center.dx + radius * 0.08, center.dy + radius * 0.60)
        ..lineTo(center.dx, center.dy + radius * 0.68)
        ..lineTo(center.dx - radius * 0.08, center.dy + radius * 0.60)
        ..close();
      canvas.drawPath(d, Paint()..color = const Color(0xFFE9FAFF));
      break;

    case AvatarStyle.dsaCap:
      // Forward streetwear cap with fiery accent brim + cool visor eyes
      _drawEyes(canvas, headCenter, headR, fierce: true);
      final capRect = Rect.fromCenter(
        center: Offset(headCenter.dx, headCenter.dy - headR * 0.58),
        width: headR * 2.15,
        height: headR * 1.15,
      );
      canvas.drawArc(capRect, math.pi, math.pi, true, Paint()..color = const Color(0xFF1A1423));
      // Cap bill
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(headCenter.dx + headR * 0.16, headCenter.dy - headR * 0.52),
            width: headR * 2.15,
            height: headR * 0.28,
          ),
          Radius.circular(headR * 0.14),
        ),
        Paint()..color = profile.accent,
      );
      // Glowing streak badge on cap
      canvas.drawCircle(
        Offset(headCenter.dx, headCenter.dy - headR * 0.85),
        headR * 0.18,
        Paint()..color = profile.accent,
      );
      // Small beard trim
      canvas.drawArc(
        Rect.fromCircle(center: headCenter, radius: headR * 0.92),
        0.35,
        math.pi - 0.70,
        false,
        Paint()
          ..color = profile.hairColor.withValues(alpha: 0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, headR * 0.14),
      );
      break;

    case AvatarStyle.qaziAviators:
      // Smooth styled sweep + classic gold-rim aviators
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(headCenter.dx - headR * 0.12, headCenter.dy - headR * 0.72),
          width: headR * 1.85,
          height: headR * 0.95,
        ),
        math.pi * 1.02,
        math.pi * 0.95,
        true,
        Paint()..color = profile.hairColor,
      );
      _drawSunglasses(canvas, headCenter, headR, rimColor: const Color(0xFFFFD86A), lensTint: const Color(0xFF0A2A3B));
      break;

    case AvatarStyle.munawarSpecs:
      // Crisp curls + signature round spectacles + subtle beard
      for (int i = -2; i <= 2; i++) {
        canvas.drawCircle(
          Offset(headCenter.dx + i * headR * 0.34, headCenter.dy - headR * 0.84 + i.abs() * headR * 0.08),
          headR * 0.28,
          Paint()..color = profile.hairColor,
        );
      }
      _drawEyes(canvas, headCenter, headR);
      final specPaint = Paint()
        ..color = profile.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, radius * 0.055);
      canvas.drawCircle(
        Offset(headCenter.dx - headR * 0.36, headCenter.dy - headR * 0.02),
        headR * 0.29,
        specPaint,
      );
      canvas.drawCircle(
        Offset(headCenter.dx + headR * 0.36, headCenter.dy - headR * 0.02),
        headR * 0.29,
        specPaint,
      );
      canvas.drawLine(
        Offset(headCenter.dx - headR * 0.07, headCenter.dy - headR * 0.02),
        Offset(headCenter.dx + headR * 0.07, headCenter.dy - headR * 0.02),
        specPaint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: headCenter, radius: headR * 0.94),
        0.4,
        math.pi - 0.8,
        false,
        Paint()
          ..color = profile.hairColor.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, headR * 0.16),
      );
      break;

    case AvatarStyle.elvishShades:
      // Thick gold chain + retro gold shades + spiky hair
      final chainPaint = Paint()
        ..color = const Color(0xFFFFD84D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.8, radius * 0.085)
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + radius * 0.44),
          width: radius * 0.72,
          height: radius * 0.42,
        ),
        0.15,
        math.pi - 0.30,
        false,
        chainPaint,
      );
      // Hair spike silhouette
      final spikes = Path()
        ..moveTo(headCenter.dx - headR * 0.95, headCenter.dy - headR * 0.55)
        ..lineTo(headCenter.dx - headR * 0.55, headCenter.dy - headR * 1.18)
        ..lineTo(headCenter.dx - headR * 0.10, headCenter.dy - headR * 0.88)
        ..lineTo(headCenter.dx + headR * 0.25, headCenter.dy - headR * 1.24)
        ..lineTo(headCenter.dx + headR * 0.75, headCenter.dy - headR * 0.85)
        ..lineTo(headCenter.dx + headR * 0.98, headCenter.dy - headR * 0.50)
        ..close();
      canvas.drawPath(spikes, Paint()..color = profile.hairColor);
      _drawSunglasses(canvas, headCenter, headR, rimColor: profile.accent);
      break;

    case AvatarStyle.hinaCrown:
      // Glam cat-eye star shades + showstopper crown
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
      canvas.drawPath(crown, Paint()..color = const Color(0xFFFFD84D));
      canvas.drawPath(
        crown,
        Paint()
          ..color = profile.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.9, radius * 0.035),
      );
      _drawStar(
        canvas,
        Offset(headCenter.dx - headR * 0.36, headCenter.dy - headR * 0.02),
        headR * 0.29,
        profile.accent,
      );
      _drawStar(
        canvas,
        Offset(headCenter.dx + headR * 0.36, headCenter.dy - headR * 0.02),
        headR * 0.29,
        profile.accent,
      );
      break;

    case AvatarStyle.abduHeadband:
      _drawEyes(canvas, headCenter, headR);
      final band = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(headCenter.dx, headCenter.dy - headR * 0.56),
          width: headR * 2.1,
          height: headR * 0.42,
        ),
        Radius.circular(headR * 0.2),
      );
      canvas.drawRRect(band, Paint()..color = profile.accent);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(headCenter.dx, headCenter.dy - headR * 0.56),
          width: headR * 0.34,
          height: headR * 0.42,
        ),
        Paint()..color = Colors.white,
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

void _drawSunglasses(
  Canvas canvas,
  Offset headCenter,
  double headR, {
  required Color rimColor,
  Color lensTint = const Color(0xFF14091E),
}) {
  final shadePaint = Paint()..color = lensTint;
  final rimPaint = Paint()
    ..color = rimColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.0, headR * 0.13);
  final leftL = Rect.fromCenter(
    center: Offset(headCenter.dx - headR * 0.38, headCenter.dy - headR * 0.03),
    width: headR * 0.64,
    height: headR * 0.44,
  );
  final rightL = Rect.fromCenter(
    center: Offset(headCenter.dx + headR * 0.38, headCenter.dy - headR * 0.03),
    width: headR * 0.64,
    height: headR * 0.44,
  );
  canvas.drawOval(leftL, shadePaint);
  canvas.drawOval(rightL, shadePaint);
  canvas.drawOval(leftL, rimPaint);
  canvas.drawOval(rightL, rimPaint);
  canvas.drawLine(
    Offset(headCenter.dx - headR * 0.07, headCenter.dy - headR * 0.06),
    Offset(headCenter.dx + headR * 0.07, headCenter.dy - headR * 0.06),
    rimPaint,
  );
  final glint = Paint()
    ..color = Colors.white.withValues(alpha: 0.62)
    ..strokeWidth = math.max(0.8, headR * 0.08)
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(
    Offset(leftL.left + leftL.width * 0.25, leftL.top + leftL.height * 0.22),
    Offset(leftL.left + leftL.width * 0.45, leftL.bottom - leftL.height * 0.25),
    glint,
  );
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

class StudioEyePainter extends CustomPainter {
  final double phase;
  const StudioEyePainter({this.phase = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final w = size.width;
    final h = size.height;

    final auraPaint = Paint()
      ..color = const Color(0xFFFFB72B).withValues(alpha: 0.22 + 0.08 * math.sin(phase * 2))
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.22);
    canvas.drawOval(Rect.fromCenter(center: c, width: w * 0.96, height: h * 0.72), auraPaint);

    final eyePath = Path()
      ..moveTo(c.dx - w * 0.47, c.dy)
      ..quadraticBezierTo(c.dx, c.dy - h * 0.62, c.dx + w * 0.47, c.dy)
      ..quadraticBezierTo(c.dx, c.dy + h * 0.62, c.dx - w * 0.47, c.dy)
      ..close();

    canvas.drawPath(
      eyePath,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF3E116E), Color(0xFF130628)],
        ).createShader(Rect.fromCenter(center: c, width: w, height: h)),
    );

    canvas.save();
    canvas.clipPath(eyePath);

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

    canvas.drawCircle(c, irisR * 0.48, Paint()..color = const Color(0xFF0A0318));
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
