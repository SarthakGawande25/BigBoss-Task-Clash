import 'dart:math' as math;
import 'package:flame/components.dart';
import '../components/fighter_component.dart';

class BotDecision {
  final Vector2 moveDir;
  final bool triggerShove;
  final bool triggerMicDrop;

  const BotDecision({
    required this.moveDir,
    this.triggerShove = false,
    this.triggerMicDrop = false,
  });
}

/// Smart tactical AI for 1v1 rivals and 2v2 teammates/opponents.
/// Chases vulnerable targets, avoids the glowing hazard ring, dodges
/// incoming dashes, aims shoves outward, and drops shockwaves at high value.
class BotBrain {
  static final math.Random _rng = math.Random();

  static BotDecision decide({
    required FighterEntity bot,
    required List<FighterEntity> fighters,
    required double arenaRadius,
    required double dt,
  }) {
    bot.aiDecisionTimer -= dt;
    bot.aiThinkPhase += dt;
    if (bot.aiDecisionTimer <= 0) {
      bot.aiDecisionTimer = 0.7 + _rng.nextDouble() * 0.9;
      if (_rng.nextDouble() < 0.45) {
        bot.aiStrafeSign = -bot.aiStrafeSign;
      }
    }

    final enemies = fighters
        .where((f) => f.isActive && f.team != bot.team)
        .toList();
    final allies = fighters
        .where((f) => f.isActive && f.team == bot.team && f.id != bot.id)
        .toList();

    final distFromCenter = bot.position.length;
    final toCenter = distFromCenter > 0.001
        ? (-bot.position / distFromCenter)
        : Vector2(0, 0);

    // Emergency self-preservation if very close to hazard ring
    final dangerZone = arenaRadius * 0.76;
    if (distFromCenter > dangerZone) {
      final urgency = ((distFromCenter - dangerZone) / (arenaRadius * 0.24)).clamp(0.0, 1.0);
      final move = toCenter.clone();
      bool emergencyDash = false;
      // If flying outward fast near the rim, dash back inside!
      final outwardSpeed = distFromCenter > 0.001
          ? bot.velocity.dot(bot.position / distFromCenter)
          : 0.0;
      if (bot.canShove && (distFromCenter > arenaRadius * 0.88 || outwardSpeed > 110)) {
        emergencyDash = true;
      }
      // Subtle blend toward nearest enemy if safe enough
      if (enemies.isNotEmpty && urgency < 0.55) {
        final target = _pickTarget(bot, enemies, arenaRadius);
        final toT = (target.position - bot.position);
        if (toT.length2 > 1) {
          toT.normalize();
          move.add(toT * 0.35);
        }
      }
      if (move.length2 > 0.001) move.normalize();
      return BotDecision(
        moveDir: move,
        triggerShove: emergencyDash,
        triggerMicDrop: bot.canMicDrop &&
            enemies.any((e) => (e.position - bot.position).length < bot.profile.micRadius * 0.86),
      );
    }

    if (enemies.isEmpty) {
      return BotDecision(moveDir: toCenter * 0.6);
    }

    final target = _pickTarget(bot, enemies, arenaRadius);
    final toTarget = target.position - bot.position;
    final targetDist = toTarget.length;
    final targetDir = targetDist > 0.001 ? toTarget / targetDist : Vector2(1, 0);

    final steer = Vector2.zero();

    // Base chase vector with slight strafe arc so movement feels alive
    final tangent = Vector2(-targetDir.y, targetDir.x) * bot.aiStrafeSign;
    final orbitFactor = targetDist < 95 ? 0.42 : 0.22;
    steer.add(targetDir * (1.0 - orbitFactor * 0.35));
    steer.add(tangent * (orbitFactor * (0.6 + 0.4 * math.sin(bot.aiThinkPhase * 2.2))));

    // Prefer getting slightly *inside* the target (between center and target)
    // so our shoves knock them straight out toward the hazard ring!
    final targetFromCenter = target.position.length;
    if (targetFromCenter > 24 && targetDist < 140) {
      final idealSpot = target.position - (target.position / targetFromCenter) * 44;
      final toIdeal = idealSpot - bot.position;
      if (toIdeal.length2 > 1) {
        steer.add(toIdeal.normalized() * 0.55);
      }
    }

    // Dodge incoming dashing enemies perpendicularly
    for (final e in enemies) {
      if (e.isDashing) {
        final fromEnemy = bot.position - e.position;
        final d = fromEnemy.length;
        if (d < 130 && d > 1) {
          final alignment = (fromEnemy / d).dot(e.facing);
          if (alignment > 0.65) {
            final side = Vector2(-e.facing.y, e.facing.x);
            final sign = fromEnemy.dot(side) >= 0 ? 1.0 : -1.0;
            steer.add(side * (sign * 1.4));
          }
        }
      }
    }

    // Gentle separation from allies so 2v2 teammates spread out & flank
    for (final a in allies) {
      final diff = bot.position - a.position;
      final d = diff.length;
      if (d < 78 && d > 0.5) {
        steer.add((diff / d) * (0.85 * (1 - d / 78)));
      }
    }

    // Soft inward bias approaching outer edge
    if (distFromCenter > arenaRadius * 0.58) {
      final t = (distFromCenter - arenaRadius * 0.58) / (arenaRadius * 0.25);
      steer.add(toCenter * (t * 0.95));
    }

    if (steer.length2 > 0.001) {
      steer.normalize();
    }

    // Decide SHOVE / DASH
    bool doShove = false;
    if (bot.canShove && targetDist > 38 && targetDist < 168) {
      // Only dash toward the edge if we have room to stop or we're well inside
      final align = targetDir.dot(steer);
      final targetNearEdge = target.position.length > arenaRadius * 0.48;
      final botSafe = distFromCenter < arenaRadius * 0.68;
      if (align > 0.55 && (botSafe || targetNearEdge)) {
        // Probabilistic timing so bots feel smart yet fair
        if (_rng.nextDouble() < (targetNearEdge ? 0.14 : 0.045)) {
          doShove = true;
        }
      }
    }

    // Decide MIC DROP radial shockwave
    bool doMic = false;
    if (bot.canMicDrop) {
      int hitCount = 0;
      int nearEdgeHits = 0;
      for (final e in enemies) {
        final d = (e.position - bot.position).length;
        if (d < bot.profile.micRadius * 0.88) {
          hitCount++;
          if (e.position.length > arenaRadius * 0.56) {
            nearEdgeHits++;
          }
        }
      }
      if (hitCount >= 2 || (nearEdgeHits >= 1 && _rng.nextDouble() < 0.09)) {
        doMic = true;
      } else if (hitCount == 1 && _rng.nextDouble() < 0.028) {
        doMic = true;
      }
    }

    return BotDecision(
      moveDir: doShove ? targetDir : steer,
      triggerShove: doShove,
      triggerMicDrop: doMic,
    );
  }

  static FighterEntity _pickTarget(
    FighterEntity bot,
    List<FighterEntity> enemies,
    double arenaRadius,
  ) {
    FighterEntity best = enemies.first;
    double bestScore = -1e9;
    for (final e in enemies) {
      final d = (e.position - bot.position).length;
      final edgeBonus = (e.position.length / arenaRadius) * 110.0;
      final score = edgeBonus - d;
      if (score > bestScore) {
        bestScore = score;
        best = e;
      }
    }
    return best;
  }
}
