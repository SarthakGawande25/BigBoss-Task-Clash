import 'dart:math' as math;
import 'package:flame/components.dart';
import '../../models/game_config.dart';
import '../components/fighter_component.dart';

class BotDecision {
  final Vector2 moveDir;
  final bool triggerShove;
  final bool triggerPower;
  final bool triggerUlt;

  const BotDecision({
    required this.moveDir,
    this.triggerShove = false,
    this.triggerPower = false,
    this.triggerUlt = false,
  });
}

/// Difficulty-aware tactical AI supporting EASY, PRO, and LEGENDARY modes.
class BotBrain {
  static final math.Random _rng = math.Random();

  static BotDecision decide({
    required FighterEntity bot,
    required List<FighterEntity> fighters,
    required double arenaRadius,
    required DifficultyLevel difficulty,
    required double dt,
  }) {
    final aggression = switch (difficulty) {
      DifficultyLevel.easy => 0.45,
      DifficultyLevel.pro => 1.0,
      DifficultyLevel.legendary => 1.65,
    };
    final dangerZone = switch (difficulty) {
      DifficultyLevel.easy => arenaRadius * 0.84,
      DifficultyLevel.pro => arenaRadius * 0.76,
      DifficultyLevel.legendary => arenaRadius * 0.68,
    };
    final dodgeStrength = switch (difficulty) {
      DifficultyLevel.easy => 0.35,
      DifficultyLevel.pro => 1.25,
      DifficultyLevel.legendary => 2.1,
    };

    bot.aiDecisionTimer -= dt;
    bot.aiThinkPhase += dt;
    if (bot.aiDecisionTimer <= 0) {
      bot.aiDecisionTimer = switch (difficulty) {
        DifficultyLevel.easy => 1.1 + _rng.nextDouble() * 0.8,
        DifficultyLevel.pro => 0.65 + _rng.nextDouble() * 0.75,
        DifficultyLevel.legendary => 0.35 + _rng.nextDouble() * 0.45,
      };
      if (_rng.nextDouble() < 0.45) {
        bot.aiStrafeSign = -bot.aiStrafeSign;
      }
    }

    final enemies = fighters.where((f) => f.isActive && f.team != bot.team).toList();
    final allies = fighters.where((f) => f.isActive && f.team == bot.team && f.id != bot.id).toList();

    final distFromCenter = bot.position.length;
    final toCenter = distFromCenter > 0.001 ? (-bot.position / distFromCenter) : Vector2.zero();

    if (distFromCenter > dangerZone) {
      final urgency = ((distFromCenter - dangerZone) / (arenaRadius - dangerZone)).clamp(0.0, 1.0);
      final move = toCenter.clone();
      final outwardSpeed = distFromCenter > 0.001
          ? bot.velocity.dot(bot.position / distFromCenter)
          : 0.0;
      final shouldRecoverDash = bot.canShove &&
          (difficulty == DifficultyLevel.legendary
              ? (distFromCenter > arenaRadius * 0.82 || outwardSpeed > 80)
              : (difficulty == DifficultyLevel.pro &&
                  (distFromCenter > arenaRadius * 0.88 || outwardSpeed > 120)));
      if (enemies.isNotEmpty && urgency < 0.50) {
        final target = _pickTarget(bot, enemies, arenaRadius);
        final toT = target.position - bot.position;
        if (toT.length2 > 1) move.add(toT.normalized() * 0.32);
      }
      if (move.length2 > 0.001) move.normalize();
      return BotDecision(
        moveDir: move,
        triggerShove: shouldRecoverDash,
        triggerPower: bot.canPower &&
            difficulty != DifficultyLevel.easy &&
            enemies.any((e) => (e.position - bot.position).length < bot.profile.powerRadius * 0.88),
        triggerUlt: bot.canUlt &&
            difficulty == DifficultyLevel.legendary &&
            enemies.any((e) => (e.position - bot.position).length < bot.profile.ultRadius * 0.90),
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
    final tangent = Vector2(-targetDir.y, targetDir.x) * bot.aiStrafeSign;
    final orbitFactor = targetDist < 95 ? 0.42 : 0.22;
    steer.add(targetDir * (1.0 - orbitFactor * 0.35));
    steer.add(tangent * (orbitFactor * (0.6 + 0.4 * math.sin(bot.aiThinkPhase * 2.2))));

    // Smart edge-trap positioning (stronger on PRO & LEGENDARY)
    final targetFromCenter = target.position.length;
    if (difficulty != DifficultyLevel.easy && targetFromCenter > 24 && targetDist < 145) {
      final idealSpot = target.position - (target.position / targetFromCenter) * 44;
      final toIdeal = idealSpot - bot.position;
      if (toIdeal.length2 > 1) {
        steer.add(toIdeal.normalized() * (difficulty == DifficultyLevel.legendary ? 0.85 : 0.55));
      }
    }

    // Dodge incoming dashes
    for (final e in enemies) {
      if (e.isDashing) {
        final fromEnemy = bot.position - e.position;
        final d = fromEnemy.length;
        if (d < 135 && d > 1) {
          final alignment = (fromEnemy / d).dot(e.facing);
          if (alignment > 0.60) {
            final side = Vector2(-e.facing.y, e.facing.x);
            final sign = fromEnemy.dot(side) >= 0 ? 1.0 : -1.0;
            steer.add(side * (sign * dodgeStrength));
          }
        }
      }
    }

    for (final a in allies) {
      final diff = bot.position - a.position;
      final d = diff.length;
      if (d < 78 && d > 0.5) {
        steer.add((diff / d) * (0.85 * (1 - d / 78)));
      }
    }

    if (distFromCenter > arenaRadius * 0.58) {
      final t = (distFromCenter - arenaRadius * 0.58) / (arenaRadius * 0.25);
      steer.add(toCenter * (t * 0.95));
    }

    if (steer.length2 > 0.001) steer.normalize();

    bool doShove = false;
    if (bot.canShove && targetDist > 34 && targetDist < 170) {
      final align = targetDir.dot(steer);
      final targetNearEdge = target.position.length > arenaRadius * 0.45;
      final botSafe = distFromCenter < arenaRadius * 0.68;
      if (align > 0.52 && (botSafe || targetNearEdge)) {
        final chance = (targetNearEdge ? 0.11 : 0.038) * aggression;
        if (_rng.nextDouble() < chance) doShove = true;
      }
    }

    bool doPower = false;
    if (bot.canPower) {
      int hitCount = 0;
      int nearEdgeHits = 0;
      for (final e in enemies) {
        final d = (e.position - bot.position).length;
        if (d < bot.profile.powerRadius * 0.9) {
          hitCount++;
          if (e.position.length > arenaRadius * 0.54) nearEdgeHits++;
        }
      }
      if (hitCount >= 2 || (nearEdgeHits >= 1 && _rng.nextDouble() < 0.08 * aggression)) {
        doPower = true;
      } else if (hitCount == 1 && _rng.nextDouble() < 0.025 * aggression) {
        doPower = true;
      }
    }

    bool doUlt = false;
    if (bot.canUlt && difficulty != DifficultyLevel.easy) {
      int hitCount = 0;
      int nearEdgeHits = 0;
      for (final e in enemies) {
        final d = (e.position - bot.position).length;
        if (d < bot.profile.ultRadius * 0.92) {
          hitCount++;
          if (e.position.length > arenaRadius * 0.48) nearEdgeHits++;
        }
      }
      if (hitCount >= 2 || (nearEdgeHits >= 1 && _rng.nextDouble() < 0.06 * aggression)) {
        doUlt = true;
      } else if (hitCount == 1 && _rng.nextDouble() < 0.018 * aggression) {
        doUlt = true;
      }
    }

    return BotDecision(
      moveDir: doShove ? targetDir : steer,
      triggerShove: doShove,
      triggerPower: doPower,
      triggerUlt: doUlt,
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
      final edgeBonus = (e.position.length / arenaRadius) * 115.0;
      final score = edgeBonus - d;
      if (score > bestScore) {
        bestScore = score;
        best = e;
      }
    }
    return best;
  }
}
