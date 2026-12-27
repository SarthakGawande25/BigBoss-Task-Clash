import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';

/// Custom crisp vector background ring for Flame's JoystickComponent.
class _JoystickRingComponent extends PositionComponent {
  final Color color;
  double outerRadius;
  double opacityFactor = 0.55;

  _JoystickRingComponent({
    required this.color,
    required this.outerRadius,
  }) : super(size: Vector2.all(outerRadius * 2), anchor: Anchor.center);

  void updateRadius(double r) {
    outerRadius = r;
    size.setAll(r * 2);
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    final r = outerRadius;
    canvas.drawCircle(
      c,
      r,
      Paint()..color = const Color(0xFF0A0419).withValues(alpha: 0.42 * opacityFactor + 0.14),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = color.withValues(alpha: 0.72 * opacityFactor)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
    canvas.drawCircle(
      c,
      r * 0.62,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.12 * opacityFactor)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    // Four directional cardinal ticks
    final tickPaint = Paint()
      ..color = color.withValues(alpha: 0.65 * opacityFactor)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * (r * 0.76), c.dy + math.sin(a) * (r * 0.76)),
        Offset(c.dx + math.cos(a) * (r * 0.90), c.dy + math.sin(a) * (r * 0.90)),
        tickPaint,
      );
    }
  }
}

/// Custom crisp vector thumb knob for Flame's JoystickComponent.
class _JoystickKnobComponent extends PositionComponent {
  final Color color;
  double knobRadius;
  double opacityFactor = 0.62;

  _JoystickKnobComponent({
    required this.color,
    required this.knobRadius,
  }) : super(size: Vector2.all(knobRadius * 2), anchor: Anchor.center);

  void updateRadius(double r) {
    knobRadius = r;
    size.setAll(r * 2);
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(
      c,
      knobRadius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.35),
          colors: [
            Colors.white.withValues(alpha: 0.92 * opacityFactor),
            color.withValues(alpha: 0.88 * opacityFactor),
            Color.lerp(color, Colors.black, 0.45)!
                .withValues(alpha: 0.92 * opacityFactor),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: c, radius: knobRadius)),
    );
    canvas.drawCircle(
      c,
      knobRadius - 1.2,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55 * opacityFactor)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }
}

/// Floating touch zone that wraps a real Flame [JoystickComponent].
/// When the player touches anywhere inside this zone, the joystick snaps to
/// the touch point and smoothly tracks 360° analog input with multi-touch safety.
class FloatingJoystickZone extends PositionComponent with DragCallbacks {
  final Color color;
  final String? badgeLabel;
  late final JoystickComponent joystick;
  late final _JoystickRingComponent _ring;
  late final _JoystickKnobComponent _knob;

  double baseRadius;
  double knobRadius;
  Vector2 homeCenter = Vector2.zero();
  final Vector2 _input = Vector2.zero();
  int? _activePointerId;
  bool _isDragging = false;

  FloatingJoystickZone({
    required this.color,
    this.badgeLabel,
    this.baseRadius = 50,
    this.knobRadius = 21,
  }) {
    _ring = _JoystickRingComponent(color: color, outerRadius: baseRadius);
    _knob = _JoystickKnobComponent(color: color, knobRadius: knobRadius);
    joystick = JoystickComponent(
      knob: _knob,
      background: _ring,
      margin: EdgeInsets.zero,
    )..anchor = Anchor.center;
    add(joystick);
  }

  /// Normalized 360° movement vector (length 0..1).
  Vector2 get input => _input;

  void layoutZone({
    required Vector2 zonePos,
    required Vector2 zoneSize,
    required Vector2 restingCenterLocal,
    required double radius,
  }) {
    position.setFrom(zonePos);
    size.setFrom(zoneSize);
    baseRadius = radius;
    knobRadius = radius * 0.42;
    _ring.updateRadius(baseRadius);
    _knob.updateRadius(knobRadius);
    joystick.size.setAll(baseRadius * 2);
    _ring.position.setFrom(joystick.size / 2);
    homeCenter.setFrom(restingCenterLocal);
    if (!_isDragging) {
      joystick.position.setFrom(homeCenter);
      _knob.position.setFrom(joystick.size / 2);
    }
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    return point.x >= 0 && point.y >= 0 && point.x <= size.x && point.y <= size.y;
  }

  @override
  void onDragStart(DragStartEvent event) {
    if (_activePointerId != null) return;
    super.onDragStart(event);
    _activePointerId = event.pointerId;
    _isDragging = true;

    // Clamp floating anchor inside the zone so the ring never clips off-screen
    final minAnchor = baseRadius * 0.72;
    final clampedX = event.localPosition.x
        .clamp(minAnchor, math.max(minAnchor, size.x - minAnchor))
        .toDouble();
    final clampedY = event.localPosition.y
        .clamp(minAnchor, math.max(minAnchor, size.y - minAnchor))
        .toDouble();
    joystick.position.setValues(clampedX, clampedY);
    _knob.position.setFrom(joystick.size / 2);
    _ring.opacityFactor = 1.0;
    _knob.opacityFactor = 1.0;
    _input.setZero();
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (event.pointerId != _activePointerId) return;
    final localInJoy = event.localEndPosition - joystick.position;
    final maxDist = baseRadius - knobRadius * 0.35;
    final dist = localInJoy.length;
    Vector2 clamped;
    if (dist > maxDist && dist > 0.001) {
      clamped = localInJoy * (maxDist / dist);
    } else {
      clamped = localInJoy;
    }
    _knob.position.setFrom(joystick.size / 2 + clamped);
    if (maxDist > 0.001) {
      _input.setValues(clamped.x / maxDist, clamped.y / maxDist);
    }
  }

  @override
  void onDragEnd(DragEndEvent event) {
    if (event.pointerId != _activePointerId) return;
    super.onDragEnd(event);
    _resetStick();
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    if (event.pointerId != _activePointerId) return;
    super.onDragCancel(event);
    _resetStick();
  }

  void _resetStick() {
    _activePointerId = null;
    _isDragging = false;
    _input.setZero();
    joystick.position.setFrom(homeCenter);
    _knob.position.setFrom(joystick.size / 2);
    _ring.opacityFactor = 0.55;
    _knob.opacityFactor = 0.62;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (badgeLabel != null && !_isDragging) {
      final painter = TextPainter(
        text: TextSpan(
          text: badgeLabel,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
            color: color.withValues(alpha: 0.72),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(
          homeCenter.x - painter.width / 2,
          homeCenter.y - baseRadius - painter.height - 4,
        ),
      );
    }
  }
}

enum ActionButtonKind { shove, micDrop, ultimate }

/// Tactile circular action button with immediate touch-down trigger,
/// crisp procedural icon, and live sweeping cooldown ring.
class ActionCircleButton extends PositionComponent with TapCallbacks {
  final ActionButtonKind kind;
  final Color color;
  final String label;
  final VoidCallback onPressed;
  final double Function() readyFractionProvider;
  final double Function() remainingSecondsProvider;

  double radius;
  bool _pressed = false;
  double _pulseTime = 0;

  ActionCircleButton({
    required this.kind,
    required this.color,
    required this.label,
    required this.onPressed,
    required this.readyFractionProvider,
    required this.remainingSecondsProvider,
    this.radius = 40,
  }) : super(size: Vector2.all(radius * 2), anchor: Anchor.center);

  void layoutButton({required Vector2 center, required double newRadius}) {
    position.setFrom(center);
    radius = newRadius;
    size.setAll(newRadius * 2);
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    final c = size / 2;
    return (point - c).length <= radius * 1.18; // generous thumb hitbox
  }

  @override
  void update(double dt) {
    super.update(dt);
    _pulseTime += dt;
  }

  @override
  void onTapDown(TapDownEvent event) {
    _pressed = true;
    onPressed();
  }

  @override
  void onTapUp(TapUpEvent event) {
    _pressed = false;
  }

  @override
  void onTapCancel(TapCancelEvent event) {
    _pressed = false;
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    final frac = readyFractionProvider().clamp(0.0, 1.0);
    final isReady = frac >= 0.999;
    final secs = remainingSecondsProvider();
    final scale = _pressed ? 0.90 : 1.0;

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale);

    // Ready glow pulse halo
    if (isReady) {
      final pulse = 0.5 + 0.5 * math.sin(_pulseTime * 5.2);
      canvas.drawCircle(
        Offset.zero,
        radius + 4 + pulse * 3,
        Paint()
          ..color = color.withValues(alpha: 0.22 + pulse * 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }

    // Main dark glass disc
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.35),
          colors: isReady
              ? [
                  Color.lerp(color, Colors.white, 0.25)!.withValues(alpha: 0.45),
                  const Color(0xFF1A0B33).withValues(alpha: 0.88),
                ]
              : [
                  const Color(0xFF1D1032).withValues(alpha: 0.78),
                  const Color(0xFF0A0416).withValues(alpha: 0.88),
                ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
    );

    // Cooldown radial sweep track
    final trackR = radius - 3.5;
    canvas.drawCircle(
      Offset.zero,
      trackR,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.6,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: trackR),
      -math.pi / 2,
      math.pi * 2 * frac,
      false,
      Paint()
        ..color = isReady ? color : color.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isReady ? 5.2 : 4.2
        ..strokeCap = StrokeCap.round,
    );

    // Crisp vector icon inside button
    final iconAlpha = isReady ? 1.0 : 0.35;
    final iconOffset = Offset(0, -radius * 0.14);
    if (kind == ActionButtonKind.shove) {
      _drawShoveIcon(canvas, iconOffset, radius * 0.36, color.withValues(alpha: iconAlpha));
    } else if (kind == ActionButtonKind.ultimate) {
      _drawUltIcon(canvas, iconOffset, radius * 0.38, color.withValues(alpha: iconAlpha));
    } else {
      _drawMicIcon(canvas, iconOffset, radius * 0.34, color.withValues(alpha: iconAlpha));
    }

    // Label or countdown number
    final text = isReady ? label : secs.toStringAsFixed(1);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: isReady ? radius * 0.24 : radius * 0.34,
          fontWeight: FontWeight.w900,
          letterSpacing: isReady ? 0.8 : 0.2,
          color: isReady ? Colors.white : Colors.white.withValues(alpha: 0.85),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(-painter.width / 2, radius * 0.38 - painter.height / 2),
    );

    canvas.restore();
  }

  void _drawShoveIcon(Canvas canvas, Offset center, double s, Color c) {
    final p = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.6, s * 0.26)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Double forward dash chevrons
    final c1 = Path()
      ..moveTo(center.dx - s * 0.72, center.dy - s * 0.55)
      ..lineTo(center.dx - s * 0.08, center.dy)
      ..lineTo(center.dx - s * 0.72, center.dy + s * 0.55);
    final c2 = Path()
      ..moveTo(center.dx - s * 0.02, center.dy - s * 0.62)
      ..lineTo(center.dx + s * 0.68, center.dy)
      ..lineTo(center.dx - s * 0.02, center.dy + s * 0.62);
    canvas.drawPath(c1, p..color = c.withValues(alpha: c.a * 0.65));
    canvas.drawPath(c2, p..color = Colors.white.withValues(alpha: c.a));
  }

  void _drawMicIcon(Canvas canvas, Offset center, double s, Color c) {
    // Sonic arcs around microphone
    final arcPaint = Paint()
      ..color = c.withValues(alpha: c.a * 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, s * 0.14)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: s * 1.15),
      -0.65,
      1.3,
      false,
      arcPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: s * 1.15),
      math.pi - 0.65,
      1.3,
      false,
      arcPaint,
    );

    // Mic capsule
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(center.dx, center.dy - s * 0.18), width: s * 0.74, height: s * 1.05),
        Radius.circular(s * 0.37),
      ),
      Paint()..color = Colors.white.withValues(alpha: c.a),
    );
    // Stand stem & base
    final stand = Paint()
      ..color = c
      ..strokeWidth = math.max(2.0, s * 0.16)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx, center.dy + s * 0.36),
      Offset(center.dx, center.dy + s * 0.78),
      stand,
    );
    canvas.drawLine(
      Offset(center.dx - s * 0.42, center.dy + s * 0.78),
      Offset(center.dx + s * 0.42, center.dy + s * 0.78),
      stand,
    );
  }

  void _drawUltIcon(Canvas canvas, Offset center, double s, Color c) {
    final path = Path();
    const pts = 8;
    for (int i = 0; i < pts * 2; i++) {
      final r = i.isEven ? s * 0.98 : s * 0.44;
      final a = -math.pi / 2 + i * math.pi / pts;
      final pt = Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = c);
    canvas.drawCircle(center, s * 0.30, Paint()..color = Colors.white.withValues(alpha: c.a));
  }
}
