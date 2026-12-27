import 'dart:math' as math;
import 'package:flutter/material.dart';

enum _FxKind { circle, spark, confetti, ring, star }

class _FxItem {
  _FxKind kind;
  double x, y;
  double vx, vy;
  double size;
  double age = 0;
  double maxAge;
  double rotation;
  double vRot;
  Color color;
  double endSize;

  _FxItem({
    required this.kind,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.maxAge,
    required this.color,
    this.rotation = 0,
    this.vRot = 0,
    this.endSize = 0,
  });
}

/// Fast procedural particle manager drawn inside Flame world space.
class ParticleFxManager {
  final List<_FxItem> _items = [];
  final math.Random _rng = math.Random();

  void clear() => _items.clear();

  void update(double dt) {
    for (int i = _items.length - 1; i >= 0; i--) {
      final p = _items[i];
      p.age += dt;
      if (p.age >= p.maxAge) {
        _items.removeAt(i);
        continue;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.rotation += p.vRot * dt;
      // Gentle drag
      final drag = math.exp(-3.4 * dt);
      p.vx *= drag;
      p.vy *= drag;
    }
    // Safety cap to keep 60fps rock-solid on lower-end Android phones
    if (_items.length > 260) {
      _items.removeRange(0, _items.length - 260);
    }
  }

  void spawnDashTrail(double x, double y, double dirX, double dirY, Color color) {
    _items.add(
      _FxItem(
        kind: _FxKind.circle,
        x: x - dirX * 10 + (_rng.nextDouble() - 0.5) * 14,
        y: y - dirY * 10 + (_rng.nextDouble() - 0.5) * 14,
        vx: -dirX * (40 + _rng.nextDouble() * 55) + (_rng.nextDouble() - 0.5) * 40,
        vy: -dirY * (40 + _rng.nextDouble() * 55) + (_rng.nextDouble() - 0.5) * 40,
        size: 13 + _rng.nextDouble() * 8,
        endSize: 2,
        maxAge: 0.28 + _rng.nextDouble() * 0.12,
        color: color,
      ),
    );
  }

  void spawnDust(double x, double y, Color color) {
    _items.add(
      _FxItem(
        kind: _FxKind.circle,
        x: x + (_rng.nextDouble() - 0.5) * 10,
        y: y + (_rng.nextDouble() - 0.5) * 10,
        vx: (_rng.nextDouble() - 0.5) * 35,
        vy: (_rng.nextDouble() - 0.5) * 35,
        size: 6 + _rng.nextDouble() * 5,
        endSize: 1.5,
        maxAge: 0.35 + _rng.nextDouble() * 0.15,
        color: color,
      ),
    );
  }

  void spawnCollisionSparks(double x, double y, Color color, {int count = 12, double power = 1.0}) {
    _items.add(
      _FxItem(
        kind: _FxKind.ring,
        x: x,
        y: y,
        vx: 0,
        vy: 0,
        size: 8,
        endSize: 42 * power,
        maxAge: 0.24,
        color: Colors.white,
      ),
    );
    for (int i = 0; i < count; i++) {
      final a = _rng.nextDouble() * math.pi * 2;
      final spd = (100 + _rng.nextDouble() * 200) * power;
      _items.add(
        _FxItem(
          kind: _FxKind.spark,
          x: x,
          y: y,
          vx: math.cos(a) * spd,
          vy: math.sin(a) * spd,
          size: 8 + _rng.nextDouble() * 7,
          endSize: 1,
          maxAge: 0.25 + _rng.nextDouble() * 0.18,
          rotation: a,
          color: i.isEven ? color : const Color(0xFFFFEE88),
        ),
      );
    }
  }

  void spawnRingOutBurst(double x, double y, Color teamColor) {
    final palette = [
      teamColor,
      const Color(0xFFFFD64D),
      Colors.white,
      const Color(0xFFFF68D0),
      const Color(0xFF42F5FF),
    ];
    _items.add(
      _FxItem(
        kind: _FxKind.ring,
        x: x,
        y: y,
        vx: 0,
        vy: 0,
        size: 16,
        endSize: 96,
        maxAge: 0.55,
        color: const Color(0xFFFF5555),
      ),
    );
    for (int i = 0; i < 28; i++) {
      final a = _rng.nextDouble() * math.pi * 2;
      final spd = 90 + _rng.nextDouble() * 260;
      _items.add(
        _FxItem(
          kind: i % 3 == 0 ? _FxKind.star : _FxKind.confetti,
          x: x,
          y: y,
          vx: math.cos(a) * spd,
          vy: math.sin(a) * spd,
          size: 7 + _rng.nextDouble() * 6,
          endSize: 2,
          maxAge: 0.65 + _rng.nextDouble() * 0.45,
          rotation: _rng.nextDouble() * math.pi * 2,
          vRot: (_rng.nextDouble() - 0.5) * 14,
          color: palette[i % palette.length],
        ),
      );
    }
  }

  void spawnSpinStar(double x, double y, Color color) {
    _items.add(
      _FxItem(
        kind: _FxKind.star,
        x: x + (_rng.nextDouble() - 0.5) * 16,
        y: y + (_rng.nextDouble() - 0.5) * 16,
        vx: (_rng.nextDouble() - 0.5) * 50,
        vy: (_rng.nextDouble() - 0.5) * 50,
        size: 6 + _rng.nextDouble() * 4,
        endSize: 1,
        maxAge: 0.36,
        rotation: _rng.nextDouble() * math.pi,
        vRot: 8,
        color: color,
      ),
    );
  }

  void render(Canvas canvas) {
    for (final p in _items) {
      final t = (p.age / p.maxAge).clamp(0.0, 1.0);
      final alpha = (1.0 - t) * (1.0 - t * 0.35);
      final size = p.size + (p.endSize - p.size) * t;
      final c = p.color.withValues(alpha: alpha.clamp(0.0, 1.0));

      switch (p.kind) {
        case _FxKind.circle:
          canvas.drawCircle(Offset(p.x, p.y), math.max(0.5, size), Paint()..color = c);
          break;
        case _FxKind.spark:
          canvas.save();
          canvas.translate(p.x, p.y);
          canvas.rotate(p.rotation);
          canvas.drawLine(
            Offset(-size, 0),
            Offset(size, 0),
            Paint()
              ..color = c
              ..strokeWidth = math.max(1.2, 3.2 * (1 - t))
              ..strokeCap = StrokeCap.round,
          );
          canvas.restore();
          break;
        case _FxKind.confetti:
          canvas.save();
          canvas.translate(p.x, p.y);
          canvas.rotate(p.rotation);
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: size * 1.4, height: size * 0.7),
            Paint()..color = c,
          );
          canvas.restore();
          break;
        case _FxKind.ring:
          canvas.drawCircle(
            Offset(p.x, p.y),
            math.max(1.0, size),
            Paint()
              ..color = c
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(1.0, 5.0 * (1 - t)),
          );
          break;
        case _FxKind.star:
          canvas.save();
          canvas.translate(p.x, p.y);
          canvas.rotate(p.rotation);
          _drawMiniStar(canvas, size, c);
          canvas.restore();
          break;
      }
    }
  }

  void _drawMiniStar(Canvas canvas, double r, Color color) {
    final path = Path();
    for (int i = 0; i < 8; i++) {
      final rad = i.isEven ? r : r * 0.4;
      final a = i * math.pi / 4;
      final pt = Offset(math.cos(a) * rad, math.sin(a) * rad);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }
}
