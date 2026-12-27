import 'dart:math' as math;
import 'package:flutter/material.dart';

class _DustMote {
  double angle;
  double dist;
  double speed;
  double size;
  double alpha;
  _DustMote(this.angle, this.dist, this.speed, this.size, this.alpha);
}

/// Renders the circular "Garden Area" Indian reality-TV stage,
/// outer terrace deck, sweeping spotlights, marquee bulbs, and glowing hazard ring.
class ArenaRenderer {
  final double arenaRadius;
  final List<_DustMote> _motes = [];

  ArenaRenderer({required this.arenaRadius}) {
    final rng = math.Random(42);
    for (int i = 0; i < 34; i++) {
      _motes.add(
        _DustMote(
          rng.nextDouble() * math.pi * 2,
          arenaRadius * (0.45 + rng.nextDouble() * 1.15),
          (rng.nextDouble() - 0.5) * 0.25,
          1.4 + rng.nextDouble() * 2.4,
          0.18 + rng.nextDouble() * 0.35,
        ),
      );
    }
  }

  /// Renders the full-screen studio backdrop behind the world transform.
  void renderStudioBackdrop(Canvas canvas, Size screenSize, double time) {
    final rect = Offset.zero & screenSize;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.08),
          radius: 0.92,
          colors: [
            Color(0xFF28104B),
            Color(0xFF16082E),
            Color(0xFF0A0318),
          ],
          stops: [0.0, 0.58, 1.0],
        ).createShader(rect),
    );

    // Subtle geometric sunburst stage rays behind the arena
    final cx = screenSize.width / 2;
    final cy = screenSize.height / 2;
    final maxR = math.max(screenSize.width, screenSize.height) * 0.78;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(time * 0.04);
    final rayPaint = Paint()
      ..color = const Color(0xFFFFC145).withValues(alpha: 0.032)
      ..style = PaintingStyle.fill;
    const rayCount = 14;
    for (int i = 0; i < rayCount; i++) {
      final a0 = (i * 2 * math.pi) / rayCount;
      final a1 = a0 + math.pi / (rayCount * 1.6);
      final path = Path()
        ..moveTo(0, 0)
        ..lineTo(math.cos(a0) * maxR, math.sin(a0) * maxR)
        ..lineTo(math.cos(a1) * maxR, math.sin(a1) * maxR)
        ..close();
      canvas.drawPath(path, rayPaint);
    }
    canvas.restore();

    // Sweeping studio spotlights from top-left and top-right corners
    _drawSpotlight(
      canvas,
      origin: Offset(screenSize.width * 0.14, -20),
      targetAngle: math.pi * 0.31 + math.sin(time * 0.65) * 0.16,
      length: screenSize.height * 1.35,
      spread: 0.14,
      color: const Color(0xFF39D2FF).withValues(alpha: 0.085),
    );
    _drawSpotlight(
      canvas,
      origin: Offset(screenSize.width * 0.86, -20),
      targetAngle: math.pi * 0.69 + math.cos(time * 0.58) * 0.16,
      length: screenSize.height * 1.35,
      spread: 0.14,
      color: const Color(0xFFFF4F8B).withValues(alpha: 0.085),
    );
    _drawSpotlight(
      canvas,
      origin: Offset(screenSize.width * 0.50, -30),
      targetAngle: math.pi * 0.50 + math.sin(time * 0.42) * 0.22,
      length: screenSize.height * 1.15,
      spread: 0.19,
      color: const Color(0xFFFFCC4D).withValues(alpha: 0.065),
    );

    // Subtle poolside / reality-TV house wall border glow on screen edges
    final edgeGlow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFFFB020).withValues(alpha: 0.10),
          Colors.transparent,
          Colors.transparent,
          const Color(0xFF1EC8FF).withValues(alpha: 0.08),
        ],
        stops: const [0.0, 0.18, 0.82, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, edgeGlow);
  }

  void _drawSpotlight(
    Canvas canvas, {
    required Offset origin,
    required double targetAngle,
    required double length,
    required double spread,
    required Color color,
  }) {
    final p1 = Offset(
      origin.dx + math.cos(targetAngle - spread) * length,
      origin.dy + math.sin(targetAngle - spread) * length,
    );
    final p2 = Offset(
      origin.dx + math.cos(targetAngle + spread) * length,
      origin.dy + math.sin(targetAngle + spread) * length,
    );
    final path = Path()
      ..moveTo(origin.dx, origin.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 0.8,
          colors: [color, color.withValues(alpha: 0.0)],
        ).createShader(
          Rect.fromCircle(center: origin, radius: length),
        ),
    );
  }

  /// Renders the circular Garden Area stage centered at (0,0) in world space.
  void renderArena(
    Canvas canvas,
    double time, {
    required double hazardIntensity,
    required List<double> dangerAngles,
  }) {
    const center = Offset.zero;

    // Outer house pool ring silhouette (deep turquoise shimmer beyond the pit)
    final poolR = arenaRadius + 52;
    canvas.drawCircle(
      center,
      poolR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF0A0518),
            const Color(0xFF0E2B4E).withValues(alpha: 0.72),
            const Color(0xFF0A1633).withValues(alpha: 0.15),
          ],
          stops: const [0.76, 0.90, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: poolR)),
    );

    // Subtle animated pool water ripple arc
    canvas.drawCircle(
      center,
      arenaRadius + 33 + math.sin(time * 2.1) * 2.5,
      Paint()
        ..color = const Color(0xFF3CE0FF).withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Deep drop-off pit shadow directly around stage platform
    canvas.drawCircle(
      const Offset(0, 10),
      arenaRadius + 18,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    // Metallic gold/plum outer stage bevel rim
    canvas.drawCircle(
      center,
      arenaRadius + 15,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xFF5D2D91),
            Color(0xFFFFB732),
            Color(0xFF42196E),
            Color(0xFFFF7A3B),
            Color(0xFF5D2D91),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: arenaRadius + 15)),
    );

    // Dark recessed hazard trench
    canvas.drawCircle(
      center,
      arenaRadius + 9,
      Paint()..color = const Color(0xFF14071F),
    );

    // Glowing hazard ring (pulses warm amber-orange, turns bright red under danger!)
    final pulse = 0.65 + 0.35 * math.sin(time * 4.8);
    final hazardColor = Color.lerp(
      const Color(0xFFFFA726),
      const Color(0xFFFF2E4C),
      (0.30 + hazardIntensity * 0.70).clamp(0.0, 1.0),
    )!;
    // Soft bloom halo
    canvas.drawCircle(
      center,
      arenaRadius + 3,
      Paint()
        ..color = hazardColor.withValues(alpha: 0.36 + pulse * 0.24 + hazardIntensity * 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14 + hazardIntensity * 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    // Crisp glowing core line
    canvas.drawCircle(
      center,
      arenaRadius + 2,
      Paint()
        ..color = Color.lerp(hazardColor, Colors.white, 0.35)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2,
    );

    // Localized hot warning arcs near endangered fighters
    if (dangerAngles.isNotEmpty) {
      final hotPaint = Paint()
        ..color = const Color(0xFFFF2442).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      for (final a in dangerAngles) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: arenaRadius + 2),
          a - 0.34,
          0.68,
          false,
          hotPaint,
        );
      }
    }

    // Lush circular Garden Area artificial grass platform
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: arenaRadius - 1)),
    );

    // Base grass radial gradient
    canvas.drawCircle(
      center,
      arenaRadius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.18, -0.22),
          radius: 1.08,
          colors: [
            Color(0xFF2CC26F),
            Color(0xFF1A9656),
            Color(0xFF116B42),
            Color(0xFF0A4730),
          ],
          stops: [0.0, 0.45, 0.82, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: arenaRadius)),
    );

    // Manicured concentric mowed lawn rings
    final stripePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22;
    for (double r = 42; r < arenaRadius; r += 44) {
      canvas.drawCircle(center, r, stripePaint);
    }

    // Subtle radial chalk lines (court markings)
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (int i = 0; i < 4; i++) {
      final a = i * math.pi / 4;
      canvas.drawLine(
        Offset(math.cos(a) * 58, math.sin(a) * 58),
        Offset(math.cos(a) * (arenaRadius - 14), math.sin(a) * (arenaRadius - 14)),
        linePaint,
      );
      canvas.drawLine(
        Offset(-math.cos(a) * 58, -math.sin(a) * 58),
        Offset(-math.cos(a) * (arenaRadius - 14), -math.sin(a) * (arenaRadius - 14)),
        linePaint,
      );
    }

    // Center "GARDEN AREA" stage medallion
    final medR = 58.0;
    canvas.drawCircle(
      center,
      medR,
      Paint()..color = const Color(0xFF0F4C38).withValues(alpha: 0.62),
    );
    canvas.drawCircle(
      center,
      medR,
      Paint()
        ..color = const Color(0xFFFFCF55).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8,
    );
    canvas.drawCircle(
      center,
      medR - 8,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Subtle center geometric eye emblem on the lawn
    final eyeW = 54.0;
    final eyeH = 26.0;
    final eyePath = Path()
      ..moveTo(-eyeW / 2, 0)
      ..quadraticBezierTo(0, -eyeH, eyeW / 2, 0)
      ..quadraticBezierTo(0, eyeH, -eyeW / 2, 0)
      ..close();
    canvas.drawPath(
      eyePath,
      Paint()
        ..color = const Color(0xFFFFD86A).withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    canvas.drawCircle(
      center,
      9.0,
      Paint()..color = const Color(0xFFFFD86A).withValues(alpha: 0.20),
    );
    canvas.drawCircle(
      center,
      4.0,
      Paint()..color = const Color(0xFF0D4432).withValues(alpha: 0.55),
    );

    // Painted curved text label below medallion
    _drawCenterLabel(canvas, 'GARDEN AREA', const Offset(0, 34), 10.5);
    _drawCenterLabel(canvas, 'TASK ARENA', const Offset(0, -34), 9.5);

    // Danger inner edge shading
    canvas.drawCircle(
      center,
      arenaRadius - 1,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.transparent,
            Colors.transparent,
            const Color(0xFFFF3A44).withValues(alpha: 0.20 + hazardIntensity * 0.22),
          ],
          stops: const [0.0, 0.80, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: arenaRadius)),
    );

    // Inner caution dashed ring (visual cue for edge distance!)
    final dashPaint = Paint()
      ..color = const Color(0xFFFFE082).withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    const dashes = 28;
    final dashStep = (math.pi * 2) / dashes;
    for (int i = 0; i < dashes; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: arenaRadius - 16),
        i * dashStep + time * 0.08,
        dashStep * 0.45,
        false,
        dashPaint,
      );
    }

    canvas.restore();

    // Reality-TV marquee bulbs around the wooden bevel rim
    const bulbCount = 24;
    for (int i = 0; i < bulbCount; i++) {
      final a = (i * math.pi * 2) / bulbCount;
      final pt = Offset(
        math.cos(a) * (arenaRadius + 13),
        math.sin(a) * (arenaRadius + 13),
      );
      final chase = (math.sin(time * 5.0 - i * 0.7) * 0.5 + 0.5);
      final bulbColor = Color.lerp(
        const Color(0xFF9C5500),
        const Color(0xFFFFF3B0),
        0.35 + chase * 0.65,
      )!;
      canvas.drawCircle(
        pt,
        2.6 + chase * 1.1,
        Paint()..color = bulbColor,
      );
    }

    // Floating studio dust motes
    for (final m in _motes) {
      final a = m.angle + time * m.speed;
      final pt = Offset(math.cos(a) * m.dist, math.sin(a) * m.dist);
      final tw = 0.5 + 0.5 * math.sin(time * 2.4 + m.angle * 3);
      canvas.drawCircle(
        pt,
        m.size,
        Paint()..color = const Color(0xFFFFE599).withValues(alpha: m.alpha * tw),
      );
    }
  }

  void _drawCenterLabel(Canvas canvas, String text, Offset center, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          letterSpacing: 2.0,
          color: Colors.white.withValues(alpha: 0.30),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(center.dx - painter.width / 2, center.dy - painter.height / 2));
  }
}
