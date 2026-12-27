import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flame/components.dart';
import '../../models/fighter_profile.dart';
import '../../models/game_config.dart';
import '../../ui/badge_painter.dart';
import 'arena_background.dart';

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
  double ultTimer = 0;
  double dashTimer = 0;
  double knockbackTimer = 0;
  double hitFlashTimer = 0;
  double slowTimer = 0;
  double armorTimer = 0;
  double spinAuraTimer = 0;
  double spawnScale = 1.0;

  // 2.5D juicy animation state
  double liftZ = 0;        // jump / bounce height off the lawn
  double liftVel = 0;
  double squashX = 1.0;    // squash & stretch on dash/impact
  double squashY = 1.0;
  double bobPhase = 0;

  // Live dialogue / emote bubble
  String emoteText = '';
  String emoteBadge = '';
  Color emoteColor = const Color(0xFFFFD84D);
  double emoteTimer = 0;
  double emoteDuration = 2.0;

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
  }) : bobPhase = id.hashCode * 0.37;

  bool get isActive => state == FighterState.active;
  bool get canShove => isActive && shoveTimer <= 0 && dashTimer <= 0;
  bool get canPower => isActive && powerTimer <= 0;
  bool get canUlt => isActive && ultTimer <= 0;
  bool get isDashing => dashTimer > 0;
  bool get isArmored => armorTimer > 0;
  bool get isSlowed => slowTimer > 0;
  bool get isSpinningAura => spinAuraTimer > 0;

  double get shoveReadyFraction =>
      (1.0 - (shoveTimer / profile.shoveCooldown)).clamp(0.0, 1.0);
  double get powerReadyFraction =>
      (1.0 - (powerTimer / profile.powerCooldown)).clamp(0.0, 1.0);
  double get ultReadyFraction =>
      (1.0 - (ultTimer / profile.ultCooldown)).clamp(0.0, 1.0);

  void showEmote(QuickEmote emote) {
    emoteText = emote.label;
    emoteBadge = emote.badge;
    emoteColor = emote.color;
    emoteTimer = emoteDuration;
  }

  void showDialogue(String line, {Color? color}) {
    emoteText = line;
    emoteBadge = '🎙';
    emoteColor = color ?? profile.accent;
    emoteTimer = 2.35;
    emoteDuration = 2.35;
  }

  void hop(double strength) {
    liftVel = math.max(liftVel, strength);
  }

  void squash(double sx, double sy) {
    squashX = sx;
    squashY = sy;
  }

  void updateAnimation(double dt) {
    // Gravity on 2.5D jump height
    if (liftZ > 0 || liftVel > 0) {
      liftZ += liftVel * dt;
      liftVel -= 580 * dt;
      if (liftZ <= 0) {
        liftZ = 0;
        if (liftVel < -90) {
          squash(1.16, 0.86);
        }
        liftVel = 0;
      }
    }
    // Smoothly spring squash/stretch back to (1,1)
    final spring = math.min(1.0, dt * 12.0);
    squashX += (1.0 - squashX) * spring;
    squashY += (1.0 - squashY) * spring;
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
    ultTimer = 0;
    dashTimer = 0;
    knockbackTimer = 0;
    hitFlashTimer = 0;
    slowTimer = 0;
    armorTimer = 0;
    spinAuraTimer = 0;
    emoteTimer = 0;
    liftZ = 0;
    liftVel = 0;
    squashX = 1;
    squashY = 1;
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
    const pY = ArenaRenderer.perspectiveY;
    final screenX = position.x;
    final screenY = position.y * pY;
    final dist = position.length;
    final nearEdge = isActive && dist > arenaRadius * 0.78;
    final drawScale = state == FighterState.eliminated
        ? (1.0 - eliminationAge * 1.05).clamp(0.05, 1.0)
        : spawnScale * (isDashing ? 1.08 : 1.0);
    final drawAlpha = state == FighterState.eliminated
        ? (1.0 - eliminationAge * 0.95).clamp(0.0, 1.0)
        : 1.0;

    if (drawAlpha <= 0.02) return;

    // Extruded drop height when eliminated (tumbles downward off the stage!)
    final fallDropY = state == FighterState.eliminated
        ? eliminationAge * eliminationAge * 210.0
        : 0.0;

    // Idle breathing bob
    final breath = isActive ? math.sin(time * 4.2 + bobPhase) * 1.8 : 0.0;
    final speedTilt = isActive ? (velocity.x / 520.0).clamp(-0.22, 0.22) : 0.0;

    canvas.save();
    canvas.translate(screenX, screenY);

    // 1. Grounded perspective shadow (stays on arena floor even when jumping)
    if (state == FighterState.active) {
      final shadowFactor = (1.0 - liftZ * 0.012).clamp(0.55, 1.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(0, 12),
          width: radius * 2.05 * shadowFactor,
          height: radius * 1.15 * shadowFactor,
        ),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.46 * shadowFactor)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );

      // Edge warning pulse ring under player
      if (nearEdge) {
        final w = 0.5 + 0.5 * math.sin(time * 18);
        canvas.drawOval(
          Rect.fromCenter(
            center: const Offset(0, 8),
            width: (radius + 11 + w * 4) * 2,
            height: (radius + 11 + w * 4) * 2 * pY,
          ),
          Paint()
            ..color = const Color(0xFFFF2E44).withValues(alpha: 0.42 + w * 0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2,
        );
      }

      // Triple cooldown arcs hugging the floor pedestal
      _drawFloorCooldownArcs(canvas, time);

      // Directional facing pointer on floor plane
      final angle = math.atan2(facing.y, facing.x);
      canvas.save();
      canvas.translate(0, 6);
      canvas.scale(1.0, pY);
      canvas.rotate(angle);
      final tipDist = radius + (isDashing ? 21 : 15);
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

    // 2. Upright 2.5D Figurine Body (elevated by liftZ / breathing bob / fall drop)
    canvas.translate(0, -liftZ + breath + fallDropY);
    canvas.scale(drawScale * squashX, drawScale * squashY);
    if (state == FighterState.eliminated) {
      canvas.rotate(spinAngle);
    } else {
      canvas.rotate(speedTilt);
    }

    // 2.5D glossy thick disc pedestal rim beneath portrait
    if (state == FighterState.active) {
      const extrude = 9.0;
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(0, extrude),
          width: radius * 1.98,
          height: radius * 1.88,
        ),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              team.dark,
              Color.lerp(team.primary, Colors.black, 0.25)!,
              team.dark,
            ],
          ).createShader(Rect.fromCircle(center: const Offset(0, extrude), radius: radius)),
      );
    }

    // Status aura rings (Armor / Starlight Spin / EMP Slow / Dash Glow)
    if (state == FighterState.active) {
      if (isArmored) {
        final pulse = 0.5 + 0.5 * math.sin(time * 14);
        canvas.drawCircle(
          Offset.zero,
          radius + 9 + pulse * 2.5,
          Paint()
            ..color = const Color(0xFFFFD84D).withValues(alpha: 0.48 + pulse * 0.26)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.4,
        );
      }
      if (isSpinningAura) {
        for (int i = 0; i < 3; i++) {
          final a = time * 13 + i * (math.pi * 2 / 3);
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: radius + 15),
            a,
            1.1,
            false,
            Paint()
              ..color = profile.accent.withValues(alpha: 0.88)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4.2
              ..strokeCap = StrokeCap.round,
          );
        }
      }
      if (isSlowed) {
        final p = Paint()
          ..color = const Color(0xFF39FF9E).withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8;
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
      if (isDashing) {
        canvas.drawCircle(
          Offset.zero,
          radius + 9,
          Paint()
            ..color = profile.accent.withValues(alpha: 0.58)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
        );
      }
    }

    // Crisp portrait badge face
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
        Paint()..color = Colors.white.withValues(alpha: f * 0.72),
      );
    }

    canvas.restore();

    if (state == FighterState.active) {
      _drawTagPill(canvas, screenX, screenY - liftZ);
    }
    if (emoteTimer > 0) {
      _drawEmoteBubble(canvas, screenX, screenY - liftZ);
    }
  }

  void _drawFloorCooldownArcs(Canvas canvas, double time) {
    const pY = ArenaRenderer.perspectiveY;
    canvas.save();
    canvas.translate(0, 7);
    canvas.scale(1.0, pY);

    final arcR = radius + 8.0;
    final rect = Rect.fromCircle(center: Offset.zero, radius: arcR);
    final trackPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    // Bottom-left arc: SHOVE
    _drawArcSegment(canvas, rect, trackPaint, math.pi * 0.62, math.pi * 0.56,
        shoveReadyFraction, const Color(0xFF42F5FF), canShove, time);
    // Top-right arc: POWER 1
    _drawArcSegment(canvas, rect, trackPaint, -math.pi * 0.18, math.pi * 0.56,
        powerReadyFraction, profile.accent, canPower, time);
    // Top-left arc: ULTIMATE
    _drawArcSegment(canvas, rect, trackPaint, -math.pi * 0.92, math.pi * 0.56,
        ultReadyFraction, const Color(0xFFFFD84D), canUlt, time);

    canvas.restore();
  }

  void _drawArcSegment(
    Canvas canvas,
    Rect rect,
    Paint track,
    double start,
    double sweep,
    double frac,
    Color color,
    bool ready,
    double time,
  ) {
    canvas.drawArc(rect, start, sweep, false, track);
    canvas.drawArc(
      rect,
      start,
      sweep * frac,
      false,
      Paint()
        ..color = ready
            ? Color.lerp(color, Colors.white, 0.25 + 0.25 * math.sin(time * 5))!
            : color.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = ready ? 4.0 : 2.8
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawTagPill(Canvas canvas, double x, double yBase) {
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
    final y = yBase + radius + 12;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, y), width: w, height: h),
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
    painter.paint(canvas, Offset(x - painter.width / 2, y - painter.height / 2));
  }

  void _drawEmoteBubble(Canvas canvas, double x, double yBase) {
    final age = emoteDuration - emoteTimer;
    final pop = age < 0.14
        ? 0.55 + (age / 0.14) * 0.58
        : (age < 0.24 ? 1.13 - (age - 0.14) * 1.3 : 1.0);
    final alpha = emoteTimer < 0.35 ? (emoteTimer / 0.35).clamp(0.0, 1.0) : 1.0;

    final tp = TextPainter(
      text: TextSpan(
        text: '$emoteBadge $emoteText',
        style: TextStyle(
          fontSize: 10.6,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
          color: const Color(0xFF140826).withValues(alpha: alpha),
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 210);

    final w = tp.width + 14;
    final h = tp.height + 7;
    final floatY = yBase - radius - 26 - (age * 6).clamp(0.0, 10.0);

    canvas.save();
    canvas.translate(x, floatY);
    canvas.scale(pop);

    final bubble = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      const Radius.circular(11),
    );
    canvas.drawRRect(
      bubble,
      Paint()..color = Color.lerp(Colors.white, emoteColor, 0.36)!.withValues(alpha: alpha * 0.96),
    );
    canvas.drawRRect(
      bubble,
      Paint()
        ..color = emoteColor.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    final tail = Path()
      ..moveTo(-5, h / 2 - 1)
      ..lineTo(0, h / 2 + 5)
      ..lineTo(5, h / 2 - 1)
      ..close();
    canvas.drawPath(
      tail,
      Paint()..color = Color.lerp(Colors.white, emoteColor, 0.36)!.withValues(alpha: alpha * 0.96),
    );
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }
}
