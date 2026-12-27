import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class _DustMote {
  double angle;
  double dist;
  double speed;
  double size;
  double alpha;
  _DustMote(this.angle, this.dist, this.speed, this.size, this.alpha);
}

/// Renders the cinematic 3D-rendered Garden Area studio backdrop
/// and the elevated 2.5D perspective-foreshortened arena pedestal.
class ArenaRenderer {
  final double arenaRadius;
  static const double perspectiveY = 0.78;
  final List<_DustMote> _motes = [];

  ArenaRenderer({required this.arenaRadius}) {
    final rng = math.Random(42);
    for (int i = 0; i < 36; i++) {
      _motes.add(
        _DustMote(
          rng.nextDouble() * math.pi * 2,
          arenaRadius * (0.42 + rng.nextDouble() * 1.18),
          (rng.nextDouble() - 0.5) * 0.24,
          1.4 + rng.nextDouble() * 2.5,
          0.22 + rng.nextDouble() * 0.36,
        ),
      );
    }
  }

  void renderStudioBackdrop(
    Canvas canvas,
    Size screenSize,
    double time, {
    ui.Image? backdropImage,
  }) {
    final rect = Offset.zero & screenSize;

    if (backdropImage != null) {
      // Draw photorealistic 3D studio backdrop with BoxFit.cover
      final imgW = backdropImage.width.toDouble();
      final imgH = backdropImage.height.toDouble();
      final scale = math.max(screenSize.width / imgW, screenSize.height / imgH);
      final drawW = imgW * scale;
      final drawH = imgH * scale;
      final src = Rect.fromLTWH(0, 0, imgW, imgH);
      final dst = Rect.fromLTWH(
        (screenSize.width - drawW) / 2,
        (screenSize.height - drawH) / 2,
        drawW,
        drawH,
      );
      canvas.drawImageRect(
        backdropImage,
        src,
        dst,
        Paint()..filterQuality = FilterQuality.high,
      );
      // Soft atmospheric depth scrim so the elevated arena & fighters pop vividly
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0, 0.06),
            radius: 0.92,
            colors: [
              Color(0x220A0318),
              Color(0x660A0318),
              Color(0xAA080214),
            ],
            stops: [0.0, 0.58, 1.0],
          ).createShader(rect),
      );
    } else {
      // Graceful fallback gradient (used in headless tests before asset decode)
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
            stops: const [0.0, 0.58, 1.0],
          ).createShader(rect),
      );
    }

    // Dynamic sweeping volumetric spotlights across the live stage
    _drawSpotlight(
      canvas,
      origin: Offset(screenSize.width * 0.14, -24),
      targetAngle: math.pi * 0.32 + math.sin(time * 0.62) * 0.16,
      length: screenSize.height * 1.4,
      spread: 0.13,
      color: const Color(0xFF39D2FF).withValues(alpha: 0.095),
    );
    _drawSpotlight(
      canvas,
      origin: Offset(screenSize.width * 0.86, -24),
      targetAngle: math.pi * 0.68 + math.cos(time * 0.55) * 0.16,
      length: screenSize.height * 1.4,
      spread: 0.13,
      color: const Color(0xFFFF4F8B).withValues(alpha: 0.095),
    );
    _drawSpotlight(
      canvas,
      origin: Offset(screenSize.width * 0.50, -28),
      targetAngle: math.pi * 0.50 + math.sin(time * 0.40) * 0.20,
      length: screenSize.height * 1.2,
      spread: 0.18,
      color: const Color(0xFFFFCC4D).withValues(alpha: 0.065),
    );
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
          colors: [color, color.withValues(alpha: 0.0)],
        ).createShader(Rect.fromCircle(center: origin, radius: length)),
    );
  }

  /// Renders the extruded 2.5D stone-and-LED pedestal wall below the top surface.
  void renderArenaPedestal(Canvas canvas, double time) {
    final wallHeight = 32.0;
    final outerRx = arenaRadius + 15.0;
    final outerRy = outerRx * perspectiveY;

    // Grounded pool reflection / drop shadow below the raised platform
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, wallHeight + 14),
        width: (arenaRadius + 38) * 2,
        height: (arenaRadius + 38) * 2 * perspectiveY,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.56)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    // Subtle animated turquoise water caustic ring around pedestal base
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, wallHeight + 4),
        width: (arenaRadius + 34 + math.sin(time * 2.2) * 3) * 2,
        height: (arenaRadius + 34 + math.sin(time * 2.2) * 3) * 2 * perspectiveY,
      ),
      Paint()
        ..color = const Color(0xFF42F0FF).withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );

    // Extruded cylindrical 3D wall body
    final wallPath = Path()
      ..moveTo(-outerRx, 0)
      ..lineTo(-outerRx, wallHeight)
      ..arcTo(
        Rect.fromCenter(center: Offset(0, wallHeight), width: outerRx * 2, height: outerRy * 2),
        math.pi,
        -math.pi,
        false,
      )
      ..lineTo(outerRx, 0)
      ..arcTo(
        Rect.fromCenter(center: Offset.zero, width: outerRx * 2, height: outerRy * 2),
        0,
        math.pi,
        false,
      )
      ..close();

    canvas.drawPath(
      wallPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFF1A0F2E),
            Color(0xFF3E245C),
            Color(0xFF281840),
            Color(0xFF4C2B6E),
            Color(0xFF140B24),
          ],
        ).createShader(Rect.fromLTWH(-outerRx, 0, outerRx * 2, wallHeight + outerRy)),
    );

    // Recessed glowing amber LED strip along the front 3D wall face
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(0, wallHeight * 0.56),
        width: (outerRx - 1) * 2,
        height: (outerRy - 1) * 2,
      ),
      0.06,
      math.pi - 0.12,
      false,
      Paint()
        ..color = const Color(0xFFFFC13B).withValues(alpha: 0.58 + 0.20 * math.sin(time * 4))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2,
    );
  }

  /// Renders the circular Garden Area top deck tilted in 2.5D perspective.
  void renderArenaSurface(
    Canvas canvas,
    double time, {
    required double hazardIntensity,
    required List<double> dangerAngles,
  }) {
    canvas.save();
    canvas.scale(1.0, perspectiveY);

    const center = Offset.zero;

    // Metallic gold/plum outer bevel rim
    canvas.drawCircle(
      center,
      arenaRadius + 15,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xFF5D2D91),
            Color(0xFFFFC847),
            Color(0xFF42196E),
            Color(0xFFFF7A3B),
            Color(0xFF5D2D91),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: arenaRadius + 15)),
    );

    // Recessed trench
    canvas.drawCircle(center, arenaRadius + 9, Paint()..color = const Color(0xFF12071D));

    // Glowing hazard ring (amber -> blazing red under danger!)
    final pulse = 0.65 + 0.35 * math.sin(time * 5.0);
    final hazardColor = Color.lerp(
      const Color(0xFFFFA726),
      const Color(0xFFFF2442),
      (0.28 + hazardIntensity * 0.72).clamp(0.0, 1.0),
    )!;
    canvas.drawCircle(
      center,
      arenaRadius + 3,
      Paint()
        ..color = hazardColor.withValues(alpha: 0.38 + pulse * 0.24 + hazardIntensity * 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15 + hazardIntensity * 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawCircle(
      center,
      arenaRadius + 2,
      Paint()
        ..color = Color.lerp(hazardColor, Colors.white, 0.38)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5,
    );

    // Localized hot warning arcs near endangered fighters
    if (dangerAngles.isNotEmpty) {
      final hotPaint = Paint()
        ..color = const Color(0xFFFF1E3D).withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      for (final a in dangerAngles) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: arenaRadius + 2),
          a - 0.36,
          0.72,
          false,
          hotPaint,
        );
      }
    }

    // Main lush luxury Garden Area surface
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: arenaRadius - 1)),
    );

    // Rich shaded grass + stone inlay radial lighting
    canvas.drawCircle(
      center,
      arenaRadius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.22, -0.28),
          radius: 1.08,
          colors: [
            Color(0xFF33CA78),
            Color(0xFF1D9D5B),
            Color(0xFF116D43),
            Color(0xFF093E2A),
          ],
          stops: [0.0, 0.44, 0.80, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: arenaRadius)),
    );

    // Manicured mowed concentric grass rings
    final stripePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22;
    for (double r = 42; r < arenaRadius; r += 44) {
      canvas.drawCircle(center, r, stripePaint);
    }

    // Subtle specular overhead light reflection across upper lawn
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-40, -64), width: 260, height: 150),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.075)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 32),
    );

    // Court radial chalk lines
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (int i = 0; i < 4; i++) {
      final a = i * math.pi / 4;
      canvas.drawLine(
        Offset(math.cos(a) * 60, math.sin(a) * 60),
        Offset(math.cos(a) * (arenaRadius - 14), math.sin(a) * (arenaRadius - 14)),
        linePaint,
      );
      canvas.drawLine(
        Offset(-math.cos(a) * 60, -math.sin(a) * 60),
        Offset(-math.cos(a) * (arenaRadius - 14), -math.sin(a) * (arenaRadius - 14)),
        linePaint,
      );
    }

    // Luxury marble & gold center medallion
    final medR = 58.0;
    canvas.drawCircle(
      center,
      medR,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF1F5D46), Color(0xFF0B3527)],
        ).createShader(Rect.fromCircle(center: center, radius: medR)),
    );
    canvas.drawCircle(
      center,
      medR,
      Paint()
        ..color = const Color(0xFFFFD155).withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );
    canvas.drawCircle(
      center,
      medR - 8,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Subtle geometric center eye emblem
    const eyeW = 54.0;
    const eyeH = 26.0;
    final eyePath = Path()
      ..moveTo(-eyeW / 2, 0)
      ..quadraticBezierTo(0, -eyeH, eyeW / 2, 0)
      ..quadraticBezierTo(0, eyeH, -eyeW / 2, 0)
      ..close();
    canvas.drawPath(
      eyePath,
      Paint()
        ..color = const Color(0xFFFFD86A).withValues(alpha: 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    canvas.drawCircle(center, 9.0, Paint()..color = const Color(0xFFFFD86A).withValues(alpha: 0.24));
    canvas.drawCircle(center, 4.0, Paint()..color = const Color(0xFF0D4432).withValues(alpha: 0.65));

    _drawCenterLabel(canvas, 'GARDEN AREA', const Offset(0, 35), 10.5);
    _drawCenterLabel(canvas, 'TASK ARENA', const Offset(0, -35), 9.5);

    // Danger inner edge glow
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
          stops: const [0.0, 0.78, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: arenaRadius)),
    );

    // Inner caution dashed ring
    final dashPaint = Paint()
      ..color = const Color(0xFFFFE082).withValues(alpha: 0.36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    const dashes = 28;
    const dashStep = (math.pi * 2) / dashes;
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

    // Animated marquee bulbs around gold bevel rim
    const bulbCount = 26;
    for (int i = 0; i < bulbCount; i++) {
      final a = (i * math.pi * 2) / bulbCount;
      final pt = Offset(
        math.cos(a) * (arenaRadius + 13),
        math.sin(a) * (arenaRadius + 13),
      );
      final chase = math.sin(time * 5.2 - i * 0.7) * 0.5 + 0.5;
      canvas.drawCircle(
        pt,
        2.5 + chase * 1.2,
        Paint()
          ..color = Color.lerp(
            const Color(0xFF9C5500),
            const Color(0xFFFFF3B0),
            0.35 + chase * 0.65,
          )!,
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

    canvas.restore();
  }

  void _drawCenterLabel(Canvas canvas, String text, Offset center, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          letterSpacing: 2.0,
          color: Colors.white.withValues(alpha: 0.34),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(center.dx - painter.width / 2, center.dy - painter.height / 2));
  }
}
