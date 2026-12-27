import 'package:flutter/material.dart';

class FloatingCallout {
  final String text;
  double x;
  double y;
  final Color color;
  final double scale;
  double age = 0;
  final double duration;

  FloatingCallout({
    required this.text,
    required this.x,
    required this.y,
    required this.color,
    this.scale = 1.0,
    this.duration = 0.78,
  });

  bool get done => age >= duration;

  void update(double dt) {
    age += dt;
    y -= 42 * dt;
  }

  void render(Canvas canvas) {
    final t = (age / duration).clamp(0.0, 1.0);
    final pop = t < 0.16 ? 0.55 + (t / 0.16) * 0.65 : 1.2 - (t - 0.16) * 0.28;
    final alpha = t < 0.65 ? 1.0 : (1.0 - (t - 0.65) / 0.35).clamp(0.0, 1.0);

    final style = TextStyle(
      fontSize: 18 * scale,
      fontWeight: FontWeight.w900,
      letterSpacing: 1.0,
      color: color.withValues(alpha: alpha),
    );
    final strokeStyle = TextStyle(
      fontSize: 18 * scale,
      fontWeight: FontWeight.w900,
      letterSpacing: 1.0,
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..color = const Color(0xFF0A0419).withValues(alpha: alpha * 0.95),
    );

    final strokePainter = TextPainter(
      text: TextSpan(text: text, style: strokeStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final fillPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();

    canvas.save();
    canvas.translate(x, y);
    canvas.scale(pop);
    final offset = Offset(-fillPainter.width / 2, -fillPainter.height / 2);
    strokePainter.paint(canvas, offset);
    fillPainter.paint(canvas, offset);
    canvas.restore();
  }
}
