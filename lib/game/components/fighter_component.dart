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

  // Cooldowns & status timers
  double shoveTimer = 0;
  double powerTimer = 0;
  double dashTimer = 0;
  double knockbackTimer = 0;
  double hitFlashTimer = 0;
  double slowTimer = 0;      // EMP / Roast Wave slow
  double armorTimer = 0;     // Knockback immunity shield
  double spinAuraTimer = 0;  // Starlight Spin deflecting aura
  double spawnScale = 1.0;

  // Live player interaction emote bubble
  String emoteText = '';
  String emoteBadge = '';
  Color emoteColor = const Color(0xFFFFD84D);
  double emoteTimer = 0;
  double emoteDuration = 1.85;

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
  bool get canPower => isActive && powerTimer <= 0;
  bool get isDashing => dashTimer > 0;
  bool get isArmored => armorTimer > 0;
  bool get isSlowed => slowTimer > 0;
  bool get isSpinningAura => spinAuraTimer > 0;

  double get shoveReadyFraction =>
      (1.0 - (shoveTimer / profile.shoveCooldown)).clamp(0.0, 1.0);

  double get powerReadyFraction =>
      (1.0 - (powerTimer / profile.powerCooldown)).clamp(0.0, 1.0);

  void showEmote(QuickEmote emote) {
    emoteText = emote.label;
    emoteBadge = emote.badge;
    emoteColor = emote.color;
    emoteTimer = emoteDuration;
  }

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
    powerTimer = 0;
    dashTimer = 0;
    knockbackTimer = 0;
    hitFlashTimer = 0;
    slowTimer = 0;
    armorTimer = 0;
    spinAuraTimer = 0;
    emoteTimer = 0;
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

      // Active knockback armor shield (Elvish Slam / Yung Dsa Cipher Rush)
      if (isArmored) {
        final pulse = 0.5 + 0.5 * math.sin(time * 14);
        canvas.drawCircle(
          Offset.zero,
          radius + 11 + pulse * 2.5,
          Paint()
            ..color = const Color(0xFFFFD84D).withValues(alpha: 0.42 + pulse * 0.25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.2,
        );
      }

      // Active Starlight Spin tornado aura (Hina)
      if (isSpinningAura) {
        for (int i = 0; i < 3; i++) {
          final a = time * 12 + i * (math.pi * 2 / 3);
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: radius + 16),
            a,
            1.1,
            false,
            Paint()
              ..color = profile.accent.withValues(alpha: 0.85)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4.0
              ..strokeCap = StrokeCap.round,
          );
        }
      }

      // Slow / EMP static ring (ScoutOP / Munawar)
      if (isSlowed) {
        final p = Paint()
          ..color = const Color(0xFF39FF9E).withValues(alpha: 0.82)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6;
        for (int i = 0; i < 6; i++) {
          final a = time * 6 + i * (math.pi / 3);
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: radius + 10),
            a,
            0.35,
            false,
            p,
          );
        }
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

      // Directional indicator arrow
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
        Paint()..color = isDashing ? const Color(0xFFFFF176) : team.glow,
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

    if (hitFlashTimer > 0 && isActive) {
      final f = (hitFlashTimer / 0.14).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()..color = Colors.white.withValues(alpha: f * 0.65),
      );
    }

    canvas.restore();

    if (state == FighterState.active) {
      _drawTagPill(canvas);
    }

    if (emoteTimer > 0) {
      _drawEmoteBubble(canvas);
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

    const powerStart = -math.pi * 0.42;
    canvas.drawArc(rect, powerStart, arcSweep, false, trackPaint);
    final powerColor = canPower
        ? Color.lerp(profile.accent, Colors.white,
            0.25 + 0.25 * math.sin(time * 4))!
        : profile.accent.withValues(alpha: 0.55);
    canvas.drawArc(
      rect,
      powerStart,
      arcSweep * powerReadyFraction,
      false,
      Paint()
        ..color = powerColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = canPower ? 3.8 : 2.8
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
          fontSize: 9.0,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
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

  void _drawEmoteBubble(Canvas canvas) {
    final age = emoteDuration - emoteTimer;
    final pop = age < 0.14 ? 0.55 + (age / 0.14) * 0.58 : (age < 0.24 ? 1.13 - (age - 0.14) * 1.3 : 1.0);
    final alpha = emoteTimer < 0.35 ? (emoteTimer / 0.35).clamp(0.0, 1.0) : 1.0;

    final tp = TextPainter(
      text: TextSpan(
        text: '$emoteBadge $emoteText',
        style: TextStyle(
          fontSize: 11.2,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
          color: const Color(0xFF140826).withValues(alpha: alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final w = tp.width + 14;
    final h = tp.height + 7;
    final floatY = position.y - radius - 28 - (age * 6).clamp(0.0, 10.0);

    canvas.save();
    canvas.translate(position.x, floatY);
    canvas.scale(pop);

    final bubble = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      const Radius.circular(11),
    );
    canvas.drawRRect(
      bubble,
      Paint()..color = Color.lerp(Colors.white, emoteColor, 0.42)!.withValues(alpha: alpha * 0.96),
    );
    canvas.drawRRect(
      bubble,
      Paint()
        ..color = emoteColor.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    // Speech tail triangle
    final tail = Path()
      ..moveTo(-5, h / 2 - 1)
      ..lineTo(0, h / 2 + 5)
      ..lineTo(5, h / 2 - 1)
      ..close();
    canvas.drawPath(
      tail,
      Paint()..color = Color.lerp(Colors.white, emoteColor, 0.42)!.withValues(alpha: alpha * 0.96),
    );
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }
}
