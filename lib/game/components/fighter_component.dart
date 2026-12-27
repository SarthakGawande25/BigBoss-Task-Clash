import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flame/components.dart';
import '../../models/fighter_profile.dart';
import '../../models/game_config.dart';
import '../../ui/badge_painter.dart';

enum FighterState { active, eliminated }

class FighterEntity {
  final String id;
  final String tag;
  final TeamSide team;
  final FighterProfile profile;
  final bool isHuman;
  final int? playerSlot; // 0 = P1, 1 = P2, null = AI

  static const double baseRadius = 27.0;

  double radius = baseRadius;
  Vector2 position = Vector2.zero();
  Vector2 velocity = Vector2.zero();
  Vector2 facing = Vector2(1, 0);

  FighterState state = FighterState.active;

  // Cooldowns & timers
  double shoveTimer = 0; // remaining cooldown
  double micTimer = 0; // remaining cooldown
  double dashTimer = 0; // active dash duration
  double knockbackTimer = 0; // reduced friction state when shoved
  double hitFlashTimer = 0; // white flash feedback
  double spawnScale = 1.0;

  // Per-dash contact memory so one dash imparts bonus shove once per target
  final Set<String> dashHitIds = {};

  // Spin-out elimination animation
  double eliminationAge = 0;
  double spinAngle = 0;
  double spinDirection = 1;
  Vector2 eliminationVel = Vector2.zero();

  // AI state
  double aiDecisionTimer = 0;
  double aiStrafeSign = 1;
  double aiThinkPhase = 0;

  FighterEntity({
    required this.id,
    required this.tag,
    required this.team,
    required this.profile,
    required this.isHuman,
    this.playerSlot,
  });

  bool get isActive => state == FighterState.active;
  bool get canShove => isActive && shoveTimer <= 0 && dashTimer <= 0;
  bool get canMicDrop => isActive && micTimer <= 0;
  bool get isDashing => dashTimer > 0;

  double get shoveReadyFraction =>
      (1.0 - (shoveTimer / profile.shoveCooldown)).clamp(0.0, 1.0);

  double get micReadyFraction =>
      (1.0 - (micTimer / profile.micCooldown)).clamp(0.0, 1.0);

  void resetForRound(Vector2 spawnPos, Vector2 lookDir) {
    position.setFrom(spawnPos);
    velocity.setZero();
    facing.setFrom(lookDir);
    if (facing.length2 > 0.0001) {
      facing.normalize();
    } else {
      facing.setValues(1, 0);
    }
    state = FighterState.active;
    shoveTimer = 0;
    micTimer = 0;
    dashTimer = 0;
    knockbackTimer = 0;
    hitFlashTimer = 0;
    eliminationAge = 0;
    spinAngle = 0;
    eliminationVel.setZero();
    dashHitIds.clear();
    spawnScale = 1.0;
  }

  void eliminate(Vector2 outwardDir) {
    if (state == FighterState.eliminated) return;
    state = FighterState.eliminated;
    eliminationAge = 0;
    spinDirection = outwardDir.x >= 0 ? 1 : -1;
    final dir = outwardDir.length2 > 0.001 ? outwardDir.normalized() : Vector2(1, 0);
    eliminationVel = dir * math.max(95.0, velocity.length * 0.65);
  }

  void render(Canvas canvas, double time, double arenaRadius) {
    final dist = position.length;
    final nearEdge = isActive && dist > arenaRadius * 0.78;
    final drawScale = state == FighterState.eliminated
        ? (1.0 - eliminationAge * 1.15).clamp(0.05, 1.0)
        : spawnScale * (isDashing ? 1.08 : 1.0);
    final drawAlpha = state == FighterState.eliminated
        ? (1.0 - eliminationAge * 1.05).clamp(0.0, 1.0)
        : 1.0;

    if (drawAlpha <= 0.02) return;

    canvas.save();
    canvas.translate(position.x, position.y);

    if (state == FighterState.active) {
      // Ground drop shadow
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, radius * 0.28 + 7),
          width: radius * 1.9,
          height: radius * 1.15,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.42),
      );

      // Edge warning pulse halo under player
      if (nearEdge) {
        final w = 0.5 + 0.5 * math.sin(time * 18);
        canvas.drawCircle(
          Offset.zero,
          radius + 9 + w * 4,
          Paint()
            ..color = const Color(0xFFFF3B47).withValues(alpha: 0.35 + w * 0.25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2,
        );
      }

      // Active dash glow aura
      if (isDashing) {
        canvas.drawCircle(
          Offset.zero,
          radius + 8,
          Paint()
            ..color = profile.accent.withValues(alpha: 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
      }

      // Dual cooldown arcs hugging the perimeter of each fighter
      _drawCooldownArcs(canvas, time);

      // Crisp directional indicator arrow pointing in facing direction
      final angle = math.atan2(facing.y, facing.x);
      canvas.save();
      canvas.rotate(angle);
      final tipDist = radius + (isDashing ? 19 : 14);
      final arrowPath = Path()
        ..moveTo(tipDist, 0)
        ..lineTo(radius + 3, -7.5)
        ..lineTo(radius + 6, 0)
        ..lineTo(radius + 3, 7.5)
        ..close();
      canvas.drawPath(
        arrowPath,
        Paint()
          ..color = isDashing ? const Color(0xFFFFF176) : team.glow,
      );
      canvas.drawPath(
        arrowPath,
        Paint()
          ..color = const Color(0xFF0A0419)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.restore();
    }

    canvas.scale(drawScale);
    if (state == FighterState.eliminated) {
      canvas.rotate(spinAngle);
    }

    // Wrap badge with alpha during elimination fade
    if (drawAlpha < 0.99) {
      canvas.saveLayer(
        Rect.fromCircle(center: Offset.zero, radius: radius + 6),
        Paint()..color = Colors.white.withValues(alpha: drawAlpha),
      );
      paintFighterBadge(
        canvas,
        center: Offset.zero,
        radius: radius,
        profile: profile,
        team: team,
      );
      canvas.restore();
    } else {
      paintFighterBadge(
        canvas,
        center: Offset.zero,
        radius: radius,
        profile: profile,
        team: team,
      );
    }

    // Hit flash ring/overlay on impact
    if (hitFlashTimer > 0 && isActive) {
      final f = (hitFlashTimer / 0.14).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()..color = Colors.white.withValues(alpha: f * 0.65),
      );
    }

    canvas.restore();

    // Compact tag pill below active fighter (never spins)
    if (state == FighterState.active) {
      _drawTagPill(canvas);
    }
  }

  void _drawCooldownArcs(Canvas canvas, double time) {
    final arcR = radius + 6.5;
    final rect = Rect.fromCircle(center: Offset.zero, radius: arcR);
    final trackPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    // Left/lower arc: SHOVE / DASH cooldown (cyan-gold)
    const shoveStart = math.pi * 0.58;
    const arcSweep = math.pi * 0.84;
    canvas.drawArc(rect, shoveStart, arcSweep, false, trackPaint);
    final shoveColor = canShove
        ? Color.lerp(const Color(0xFF42F5FF), Colors.white,
            0.25 + 0.25 * math.sin(time * 5))!
        : const Color(0xFF42F5FF).withValues(alpha: 0.55);
    canvas.drawArc(
      rect,
      shoveStart,
      arcSweep * shoveReadyFraction,
      false,
      Paint()
        ..color = shoveColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = canShove ? 3.8 : 2.8
        ..strokeCap = StrokeCap.round,
    );

    // Right/upper arc: MIC DROP cooldown (gold-magenta)
    const micStart = -math.pi * 0.42;
    canvas.drawArc(rect, micStart, arcSweep, false, trackPaint);
    final micColor = canMicDrop
        ? Color.lerp(const Color(0xFFFFD047), const Color(0xFFFF68D0),
            0.35 + 0.35 * math.sin(time * 4))!
        : const Color(0xFFFF8F3F).withValues(alpha: 0.55);
    canvas.drawArc(
      rect,
      micStart,
      arcSweep * micReadyFraction,
      false,
      Paint()
        ..color = micColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = canMicDrop ? 3.8 : 2.8
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawTagPill(Canvas canvas) {
    final pillColor = isHuman ? profile.accent : team.primary;
    final textColor = isHuman ? const Color(0xFF140826) : Colors.white;
    final painter = TextPainter(
      text: TextSpan(
        text: tag,
        style: TextStyle(
          fontSize: 9.2,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
          color: textColor,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final w = painter.width + 10;
    final h = painter.height + 3.5;
    final y = position.y + radius + 9;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(position.x, y), width: w, height: h),
      const Radius.circular(8),
    );
    canvas.drawRRect(rrect, Paint()..color = pillColor.withValues(alpha: 0.94));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFF0A0419).withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    painter.paint(
      canvas,
      Offset(position.x - painter.width / 2, y - painter.height / 2),
    );
  }
}
