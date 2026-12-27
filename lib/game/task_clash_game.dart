import 'dart:math' as math;
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/fighter_profile.dart';
import '../models/game_config.dart';
import 'ai/bot_brain.dart';
import 'components/arena_background.dart';
import 'components/fighter_component.dart';
import 'components/floating_callout.dart';
import 'components/particle_fx.dart';
import 'components/shockwave_component.dart';
import 'components/touch_controls.dart';

enum MatchPhase { countdown, playing, roundOver, matchOver, paused }

class TaskClashGame extends FlameGame with KeyboardEvents {
  final MatchConfig config;
  final VoidCallback onExitHome;

  static const double arenaRadius = 215.0;
  static const double knockOutBuffer = FighterEntity.baseRadius * 0.42;

  late final ArenaRenderer _arenaRenderer;
  final ParticleFxManager _particles = ParticleFxManager();
  final List<ShockwaveFx> _shockwaves = [];
  final List<FloatingCallout> _callouts = [];
  final List<FighterEntity> fighters = [];

  final MatchStats stats = MatchStats();

  // Notifiers consumed by lightweight Flutter overlays
  final ValueNotifier<MatchPhase> phaseNotifier = ValueNotifier(MatchPhase.countdown);
  final ValueNotifier<int> blueScoreNotifier = ValueNotifier(0);
  final ValueNotifier<int> redScoreNotifier = ValueNotifier(0);
  final ValueNotifier<int> roundNotifier = ValueNotifier(1);
  final ValueNotifier<String> bannerNotifier = ValueNotifier('3');
  final ValueNotifier<Color> bannerColorNotifier = ValueNotifier(const Color(0xFFFFD64D));
  final ValueNotifier<bool> hapticsNotifier;

  // Controls
  FloatingJoystickZone? _p1Joystick;
  ActionCircleButton? _p1ShoveBtn;
  ActionCircleButton? _p1MicBtn;

  FloatingJoystickZone? _p2Joystick;
  ActionCircleButton? _p2ShoveBtn;
  ActionCircleButton? _p2MicBtn;

  // Keyboard fallback state
  final Set<LogicalKeyboardKey> _pressedKeys = {};

  // Timing & juice
  double _worldTime = 0;
  double _phaseTimer = 0;
  double _hitstopTimer = 0;
  double _shakeTimer = 0;
  double _shakeStrength = 0;
  final math.Random _rng = math.Random();
  MatchPhase _phase = MatchPhase.countdown;
  MatchPhase _resumePhase = MatchPhase.playing;

  // Computed screen transform for arena centered at (0, 0)
  Offset _arenaScreenCenter = Offset.zero;
  double _arenaScale = 1.0;
  bool _controlsReady = false;

  TaskClashGame({
    required this.config,
    required this.onExitHome,
  }) : hapticsNotifier = ValueNotifier(config.hapticsEnabled) {
    _arenaRenderer = ArenaRenderer(arenaRadius: arenaRadius);
  }

  bool get isSplit2P => config.controlScheme == ControlScheme.splitTwoPlayer;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _buildControls();
    startNewMatch();
  }

  void _buildControls() {
    if (_controlsReady) return;
    _controlsReady = true;

    final p1Team = isSplit2P ? TeamSide.blue : config.p1Team;
    _p1Joystick = FloatingJoystickZone(
      color: p1Team.glow,
      badgeLabel: isSplit2P ? 'P1 MOVE' : null,
    );
    _p1ShoveBtn = ActionCircleButton(
      kind: ActionButtonKind.shove,
      color: const Color(0xFF42F5FF),
      label: 'SHOVE',
      onPressed: () => _triggerHumanAction(0, isMic: false),
      readyFractionProvider: () => _humanBySlot(0)?.shoveReadyFraction ?? 0,
      remainingSecondsProvider: () => _humanBySlot(0)?.shoveTimer ?? 0,
    );
    _p1MicBtn = ActionCircleButton(
      kind: ActionButtonKind.micDrop,
      color: const Color(0xFFFFCA42),
      label: 'MIC',
      onPressed: () => _triggerHumanAction(0, isMic: true),
      readyFractionProvider: () => _humanBySlot(0)?.micReadyFraction ?? 0,
      remainingSecondsProvider: () => _humanBySlot(0)?.micTimer ?? 0,
    );

    add(_p1Joystick!);
    add(_p1ShoveBtn!);
    add(_p1MicBtn!);

    if (isSplit2P) {
      _p2Joystick = FloatingJoystickZone(
        color: TeamSide.red.glow,
        badgeLabel: 'P2 MOVE',
      );
      _p2ShoveBtn = ActionCircleButton(
        kind: ActionButtonKind.shove,
        color: const Color(0xFFFF7A91),
        label: 'SHOVE',
        onPressed: () => _triggerHumanAction(1, isMic: false),
        readyFractionProvider: () => _humanBySlot(1)?.shoveReadyFraction ?? 0,
        remainingSecondsProvider: () => _humanBySlot(1)?.shoveTimer ?? 0,
      );
      _p2MicBtn = ActionCircleButton(
        kind: ActionButtonKind.micDrop,
        color: const Color(0xFFFFCA42),
        label: 'MIC',
        onPressed: () => _triggerHumanAction(1, isMic: true),
        readyFractionProvider: () => _humanBySlot(1)?.micReadyFraction ?? 0,
        remainingSecondsProvider: () => _humanBySlot(1)?.micTimer ?? 0,
      );

      add(_p2Joystick!);
      add(_p2ShoveBtn!);
      add(_p2MicBtn!);
    }

    _layoutArenaAndControls();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layoutArenaAndControls();
  }

  void _layoutArenaAndControls() {
    if (!hasLayout || size.x <= 0 || size.y <= 0) return;

    final maxArenaW = isSplit2P ? size.x * 0.48 : size.x * 0.58;
    final maxArenaH = size.y * 0.72;
    final diameter = arenaRadius * 2 + 34;
    _arenaScale = (math.min(maxArenaW, maxArenaH) / diameter).clamp(0.45, 2.2);
    _arenaScreenCenter = Offset(size.x * 0.5, size.y * 0.53);

    if (!_controlsReady) return;

    final w = size.x;
    final h = size.y;
    final topPad = h * 0.14;

    if (!isSplit2P) {
      // Solo mobile-first: floating joystick on left half, two big tactile buttons on right thumb arc
      final joyR = (h * 0.145).clamp(40.0, 62.0);
      final zoneW = w * 0.44;
      final zoneH = h - topPad;
      _p1Joystick?.layoutZone(
        zonePos: Vector2(0, topPad),
        zoneSize: Vector2(zoneW, zoneH),
        restingCenterLocal: Vector2(w * 0.14, zoneH * 0.66),
        radius: joyR,
      );

      final shoveR = (h * 0.132).clamp(38.0, 56.0);
      final micR = (h * 0.114).clamp(32.0, 48.0);
      _p1ShoveBtn?.layoutButton(
        center: Vector2(w - shoveR - math.max(22, w * 0.045), h - shoveR - math.max(22, h * 0.065)),
        newRadius: shoveR,
      );
      _p1MicBtn?.layoutButton(
        center: Vector2(w - shoveR * 2.55 - math.max(26, w * 0.048), h - micR - math.max(18, h * 0.055)),
        newRadius: micR,
      );
    } else {
      // Local 2-Player Split Controls: P1 on left edge, P2 on right edge
      final joyR = (h * 0.128).clamp(34.0, 52.0);
      final btnR = (h * 0.105).clamp(29.0, 44.0);
      final sideW = (w * 0.255).clamp(150.0, 290.0);
      final joyTop = h * 0.40;
      final joyH = h - joyTop;

      // P1 Left edge
      _p1Joystick?.layoutZone(
        zonePos: Vector2(0, joyTop),
        zoneSize: Vector2(sideW, joyH),
        restingCenterLocal: Vector2(sideW * 0.48, joyH * 0.54),
        radius: joyR,
      );
      _p1ShoveBtn?.layoutButton(
        center: Vector2(btnR + math.max(14, w * 0.02), h * 0.28),
        newRadius: btnR,
      );
      _p1MicBtn?.layoutButton(
        center: Vector2(btnR * 3.1 + math.max(18, w * 0.026), h * 0.28),
        newRadius: btnR * 0.94,
      );

      // P2 Right edge
      _p2Joystick?.layoutZone(
        zonePos: Vector2(w - sideW, joyTop),
        zoneSize: Vector2(sideW, joyH),
        restingCenterLocal: Vector2(sideW * 0.52, joyH * 0.54),
        radius: joyR,
      );
      _p2ShoveBtn?.layoutButton(
        center: Vector2(w - btnR - math.max(14, w * 0.02), h * 0.28),
        newRadius: btnR,
      );
      _p2MicBtn?.layoutButton(
        center: Vector2(w - btnR * 3.1 - math.max(18, w * 0.026), h * 0.28),
        newRadius: btnR * 0.94,
      );
    }
  }

  void toggleHaptics() {
    hapticsNotifier.value = !hapticsNotifier.value;
    if (hapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
  }

  void togglePause() {
    if (_phase == MatchPhase.matchOver) return;
    if (_phase == MatchPhase.paused) {
      _setPhase(_resumePhase);
    } else {
      _resumePhase = _phase;
      _setPhase(MatchPhase.paused);
    }
  }

  void startNewMatch() {
    stats.reset();
    blueScoreNotifier.value = 0;
    redScoreNotifier.value = 0;
    roundNotifier.value = 1;
    _spawnRoster();
    _startRound();
  }

  void _spawnRoster() {
    fighters.clear();
    final usedIds = <String>{};

    final p1Team = isSplit2P ? TeamSide.blue : config.p1Team;
    final p1Profile = FighterProfile.byId(config.p1ProfileId);
    usedIds.add(p1Profile.id);

    fighters.add(
      FighterEntity(
        id: 'p1',
        tag: isSplit2P ? 'P1' : 'YOU',
        team: p1Team,
        profile: p1Profile,
        isHuman: true,
        playerSlot: 0,
      ),
    );

    if (isSplit2P) {
      final p2Profile = FighterProfile.byId(config.p2ProfileId);
      usedIds.add(p2Profile.id);
      fighters.add(
        FighterEntity(
          id: 'p2',
          tag: 'P2',
          team: TeamSide.red,
          profile: p2Profile,
          isHuman: true,
          playerSlot: 1,
        ),
      );
    } else {
      final rivalProfile = _pickBotProfile(usedIds, preferredId: config.p2ProfileId);
      fighters.add(
        FighterEntity(
          id: 'ai_r1',
          tag: rivalProfile.shortTag,
          team: p1Team.opposite,
          profile: rivalProfile,
          isHuman: false,
        ),
      );
    }

    if (config.mode == GameMode.twoVsTwo) {
      final allyProfile = _pickBotProfile(usedIds);
      fighters.add(
        FighterEntity(
          id: 'ai_ally',
          tag: 'AI ${allyProfile.shortTag}',
          team: p1Team,
          profile: allyProfile,
          isHuman: false,
        ),
      );

      final rival2Profile = _pickBotProfile(usedIds);
      fighters.add(
        FighterEntity(
          id: 'ai_r2',
          tag: 'AI ${rival2Profile.shortTag}',
          team: p1Team.opposite,
          profile: rival2Profile,
          isHuman: false,
        ),
      );
    }
  }

  FighterProfile _pickBotProfile(Set<String> used, {String? preferredId}) {
    if (preferredId != null && !used.contains(preferredId)) {
      used.add(preferredId);
      return FighterProfile.byId(preferredId);
    }
    final available = FighterProfile.roster.where((p) => !used.contains(p.id)).toList();
    final pick = available.isNotEmpty
        ? available[_rng.nextInt(available.length)]
        : FighterProfile.roster[_rng.nextInt(FighterProfile.roster.length)];
    used.add(pick.id);
    return pick;
  }

  void _startRound() {
    _particles.clear();
    _shockwaves.clear();
    _callouts.clear();
    _hitstopTimer = 0;
    _shakeTimer = 0;
    roundNotifier.value = stats.roundNumber;

    final blues = fighters.where((f) => f.team == TeamSide.blue).toList();
    final reds = fighters.where((f) => f.team == TeamSide.red).toList();

    for (int i = 0; i < blues.length; i++) {
      final yOffset = blues.length == 1 ? 0.0 : (i == 0 ? -56.0 : 56.0);
      blues[i].resetForRound(Vector2(-108, yOffset), Vector2(1, 0));
    }
    for (int i = 0; i < reds.length; i++) {
      final yOffset = reds.length == 1 ? 0.0 : (i == 0 ? -56.0 : 56.0);
      reds[i].resetForRound(Vector2(108, yOffset), Vector2(-1, 0));
    }

    _phaseTimer = 2.2;
    bannerNotifier.value = '3';
    bannerColorNotifier.value = const Color(0xFFFFD64D);
    _setPhase(MatchPhase.countdown);
  }

  void _setPhase(MatchPhase next) {
    _phase = next;
    phaseNotifier.value = next;
  }

  FighterEntity? _humanBySlot(int slot) {
    for (final f in fighters) {
      if (f.playerSlot == slot) return f;
    }
    return null;
  }

  void _triggerHumanAction(int slot, {required bool isMic}) {
    if (_phase != MatchPhase.playing) return;
    final f = _humanBySlot(slot);
    if (f == null || !f.isActive) return;
    if (isMic) {
      _tryMicDrop(f);
    } else {
      _tryShoveDash(f);
    }
  }

  void _tryShoveDash(FighterEntity f) {
    if (!f.canShove) return;
    final dir = f.facing.length2 > 0.001 ? f.facing.normalized() : Vector2(1, 0);
    f.velocity.setFrom(dir * f.profile.dashSpeed);
    f.dashTimer = 0.22;
    f.shoveTimer = f.profile.shoveCooldown;
    f.dashHitIds.clear();
    if (f.isHuman && hapticsNotifier.value) {
      HapticFeedback.lightImpact();
    }
    for (int i = 0; i < 6; i++) {
      _particles.spawnDashTrail(f.position.x, f.position.y, dir.x, dir.y, f.team.glow);
    }
  }

  void _tryMicDrop(FighterEntity f) {
    if (!f.canMicDrop) return;
    f.micTimer = f.profile.micCooldown;
    stats.micDropsUsed++;

    _shockwaves.add(
      ShockwaveFx(
        x: f.position.x,
        y: f.position.y,
        maxRadius: f.profile.micRadius,
        color: f.profile.accent,
      ),
    );
    _callouts.add(
      FloatingCallout(
        text: 'MIC DROP!',
        x: f.position.x,
        y: f.position.y - 34,
        color: const Color(0xFFFFE566),
        scale: 1.02,
      ),
    );

    bool hitAnyone = false;
    for (final other in fighters) {
      if (!other.isActive || other.id == f.id || other.team == f.team) continue;
      final diff = other.position - f.position;
      final dist = diff.length;
      if (dist <= f.profile.micRadius + other.radius) {
        final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
        final falloff = (1.0 - (dist / (f.profile.micRadius + other.radius)) * 0.45)
            .clamp(0.45, 1.0);
        final impulse = (f.profile.micPower * falloff) / other.profile.mass;
        other.velocity.add(dir * impulse);
        other.knockbackTimer = 0.52;
        other.hitFlashTimer = 0.16;
        _particles.spawnCollisionSparks(
          other.position.x,
          other.position.y,
          f.profile.accent,
          count: 10,
          power: 1.1,
        );
        hitAnyone = true;
      }
    }

    if (hitAnyone) {
      _hitstopTimer = 0.045;
      _triggerShake(0.24, 9.5);
      if (hapticsNotifier.value) HapticFeedback.mediumImpact();
    } else {
      _triggerShake(0.14, 4.5);
      if (f.isHuman && hapticsNotifier.value) HapticFeedback.lightImpact();
    }
  }

  void _triggerShake(double duration, double strength) {
    _shakeTimer = math.max(_shakeTimer, duration);
    _shakeStrength = math.max(_shakeStrength, strength);
  }

  Vector2 _keyboardInputForSlot(int slot) {
    double dx = 0;
    double dy = 0;
    if (slot == 0) {
      if (_pressedKeys.contains(LogicalKeyboardKey.keyA)) dx -= 1;
      if (_pressedKeys.contains(LogicalKeyboardKey.keyD)) dx += 1;
      if (_pressedKeys.contains(LogicalKeyboardKey.keyW)) dy -= 1;
      if (_pressedKeys.contains(LogicalKeyboardKey.keyS)) dy += 1;
    } else {
      if (_pressedKeys.contains(LogicalKeyboardKey.arrowLeft)) dx -= 1;
      if (_pressedKeys.contains(LogicalKeyboardKey.arrowRight)) dx += 1;
      if (_pressedKeys.contains(LogicalKeyboardKey.arrowUp)) dy -= 1;
      if (_pressedKeys.contains(LogicalKeyboardKey.arrowDown)) dy += 1;
    }
    final v = Vector2(dx, dy);
    if (v.length2 > 1) v.normalize();
    return v;
  }

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _pressedKeys
      ..clear()
      ..addAll(keysPressed);
    if (event is KeyDownEvent && _phase == MatchPhase.playing) {
      if (event.logicalKey == LogicalKeyboardKey.space) {
        _triggerHumanAction(0, isMic: false);
      } else if (event.logicalKey == LogicalKeyboardKey.keyE) {
        _triggerHumanAction(0, isMic: true);
      } else if (isSplit2P && event.logicalKey == LogicalKeyboardKey.enter) {
        _triggerHumanAction(1, isMic: false);
      } else if (isSplit2P && event.logicalKey == LogicalKeyboardKey.shiftRight) {
        _triggerHumanAction(1, isMic: true);
      }
    }
    return KeyEventResult.handled;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final stepDt = dt.clamp(0.0, 0.05);
    _worldTime += stepDt;

    if (_phase == MatchPhase.paused) return;

    if (_shakeTimer > 0) {
      _shakeTimer = math.max(0, _shakeTimer - stepDt);
    }

    // Brief hitstop freezes fighters/physics while particles/shockwaves keep glowing
    if (_hitstopTimer > 0) {
      _hitstopTimer = math.max(0, _hitstopTimer - stepDt);
      _updateFx(stepDt * 0.45);
      return;
    }

    _updateFx(stepDt);

    switch (_phase) {
      case MatchPhase.countdown:
        _phaseTimer -= stepDt;
        if (_phaseTimer > 1.55) {
          bannerNotifier.value = '3';
          bannerColorNotifier.value = const Color(0xFFFFE066);
        } else if (_phaseTimer > 0.90) {
          bannerNotifier.value = '2';
          bannerColorNotifier.value = const Color(0xFFFFB732);
        } else if (_phaseTimer > 0.28) {
          bannerNotifier.value = '1';
          bannerColorNotifier.value = const Color(0xFFFF6D3F);
        } else {
          bannerNotifier.value = 'TASK ON!';
          bannerColorNotifier.value = const Color(0xFF39FFBE);
        }
        // Subtle spawn pop-in pulse
        for (final f in fighters) {
          f.spawnScale = 1.0 + 0.04 * math.sin(_worldTime * 8);
        }
        if (_phaseTimer <= 0) {
          for (final f in fighters) {
            f.spawnScale = 1.0;
          }
          bannerNotifier.value = '';
          _setPhase(MatchPhase.playing);
        }
        break;

      case MatchPhase.playing:
        _updateFighters(stepDt);
        _resolveCollisions();
        _checkRingOuts();
        break;

      case MatchPhase.roundOver:
        _updateEliminatedSpin(stepDt);
        // Keep surviving fighters drifting smoothly with friction
        for (final f in fighters) {
          if (f.isActive) {
            final drag = math.exp(-5.0 * stepDt);
            f.velocity.scale(drag);
            f.position.add(f.velocity * stepDt);
          }
        }
        _phaseTimer -= stepDt;
        if (_phaseTimer <= 0) {
          if (stats.blueScore >= config.targetKos) {
            stats.winner = TeamSide.blue;
            _setPhase(MatchPhase.matchOver);
          } else if (stats.redScore >= config.targetKos) {
            stats.winner = TeamSide.red;
            _setPhase(MatchPhase.matchOver);
          } else {
            stats.roundNumber++;
            _startRound();
          }
        }
        break;

      case MatchPhase.matchOver:
        _updateEliminatedSpin(stepDt);
        break;

      case MatchPhase.paused:
        break;
    }
  }

  void _updateFx(double dt) {
    _particles.update(dt);
    for (int i = _shockwaves.length - 1; i >= 0; i--) {
      _shockwaves[i].update(dt);
      if (_shockwaves[i].done) _shockwaves.removeAt(i);
    }
    for (int i = _callouts.length - 1; i >= 0; i--) {
      _callouts[i].update(dt);
      if (_callouts[i].done) _callouts.removeAt(i);
    }
  }

  void _updateEliminatedSpin(double dt) {
    for (final f in fighters) {
      if (f.state == FighterState.eliminated) {
        f.eliminationAge += dt;
        f.spinAngle += f.spinDirection * 15.0 * dt;
        f.position.add(f.eliminationVel * dt);
        f.eliminationVel.scale(math.exp(-1.5 * dt));
        if (f.eliminationAge < 0.7 && _rng.nextDouble() < 0.45) {
          _particles.spawnSpinStar(f.position.x, f.position.y, f.team.glow);
        }
      }
    }
  }

  void _updateFighters(double dt) {
    for (final f in fighters) {
      if (f.state == FighterState.eliminated) {
        f.eliminationAge += dt;
        f.spinAngle += f.spinDirection * 15.0 * dt;
        f.position.add(f.eliminationVel * dt);
        f.eliminationVel.scale(math.exp(-1.5 * dt));
        if (f.eliminationAge < 0.7 && _rng.nextDouble() < 0.45) {
          _particles.spawnSpinStar(f.position.x, f.position.y, f.team.glow);
        }
        continue;
      }

      if (f.shoveTimer > 0) f.shoveTimer = math.max(0, f.shoveTimer - dt);
      if (f.micTimer > 0) f.micTimer = math.max(0, f.micTimer - dt);
      if (f.dashTimer > 0) f.dashTimer = math.max(0, f.dashTimer - dt);
      if (f.knockbackTimer > 0) f.knockbackTimer = math.max(0, f.knockbackTimer - dt);
      if (f.hitFlashTimer > 0) f.hitFlashTimer = math.max(0, f.hitFlashTimer - dt);

      Vector2 moveInput;
      if (f.isHuman) {
        final stick = f.playerSlot == 0
            ? (_p1Joystick?.input ?? Vector2.zero())
            : (_p2Joystick?.input ?? Vector2.zero());
        final kb = _keyboardInputForSlot(f.playerSlot ?? 0);
        moveInput = stick.length2 > 0.01 ? stick : kb;
      } else {
        final decision = BotBrain.decide(
          bot: f,
          fighters: fighters,
          arenaRadius: arenaRadius,
          dt: dt,
        );
        moveInput = decision.moveDir;
        if (moveInput.length2 > 0.01) {
          f.facing.setFrom(moveInput.normalized());
        }
        if (decision.triggerShove) {
          _tryShoveDash(f);
        }
        if (decision.triggerMicDrop) {
          _tryMicDrop(f);
        }
      }

      if (moveInput.length2 > 0.015) {
        final dir = moveInput.normalized();
        f.facing.setFrom(dir);
        if (!f.isDashing) {
          final controlFactor = f.knockbackTimer > 0 ? 0.50 : 1.0;
          final accel = (f.profile.maxSpeed * 6.4) * controlFactor;
          f.velocity.add(moveInput * (accel * dt));
        }
        if (!f.isDashing && f.velocity.length > 105 && _rng.nextDouble() < 0.22) {
          _particles.spawnDust(f.position.x, f.position.y + 16, const Color(0xFF8BE2A8));
        }
      }

      // Friction / damping: slipperier when shoved or dashing so momentum pops!
      final frictionRate = f.isDashing
          ? 2.2
          : (f.knockbackTimer > 0 ? 2.45 : (moveInput.length2 > 0.01 ? 4.8 : 7.0));
      f.velocity.scale(math.exp(-frictionRate * dt));

      // Clamp normal running speed (never clamp dash or knockback bursts prematurely!)
      if (!f.isDashing && f.knockbackTimer <= 0 && f.velocity.length > f.profile.maxSpeed) {
        f.velocity.scale(f.profile.maxSpeed / f.velocity.length);
      }

      // Dash trail particles
      if (f.isDashing && _rng.nextDouble() < 0.82) {
        final dir = f.velocity.length2 > 1 ? f.velocity.normalized() : f.facing;
        _particles.spawnDashTrail(f.position.x, f.position.y, dir.x, dir.y, f.team.glow);
      }

      f.position.add(f.velocity * dt);
    }
  }

  void _resolveCollisions() {
    for (int i = 0; i < fighters.length; i++) {
      final a = fighters[i];
      if (!a.isActive) continue;
      for (int j = i + 1; j < fighters.length; j++) {
        final b = fighters[j];
        if (!b.isActive) continue;

        final diff = b.position - a.position;
        final dist = diff.length;
        final minDist = a.radius + b.radius;
        if (dist >= minDist) continue;

        final normal = dist > 0.0001 ? diff / dist : Vector2(1, 0);
        final overlap = minDist - dist;

        final invA = 1.0 / a.profile.mass;
        final invB = 1.0 / b.profile.mass;
        final invSum = invA + invB;

        // Positional correction so circles never stick/sink into each other
        a.position.addScaled(normal, -overlap * (invA / invSum));
        b.position.addScaled(normal, overlap * (invB / invSum));

        // Relative velocity along contact normal
        final relVel = b.velocity - a.velocity;
        final velAlongNormal = relVel.dot(normal);

        if (velAlongNormal < 0) {
          final restitution = (a.isDashing || b.isDashing) ? 1.15 : 0.92;
          final jImpulse = -(1.0 + restitution) * velAlongNormal / invSum;
          a.velocity.addScaled(normal, -jImpulse * invA);
          b.velocity.addScaled(normal, jImpulse * invB);
        }

        // Midpoint FX coordinate
        final midX = (a.position.x + b.position.x) / 2;
        final midY = (a.position.y + b.position.y) / 2;

        // Shove/Dash bonus knockback!
        final aShovesB = a.isDashing && !a.dashHitIds.contains(b.id) && a.team != b.team;
        final bShovesA = b.isDashing && !b.dashHitIds.contains(a.id) && a.team != b.team;

        if (aShovesB) {
          a.dashHitIds.add(b.id);
          final push = a.profile.shovePower / b.profile.mass;
          b.velocity.addScaled(normal, push);
          b.knockbackTimer = 0.56;
          b.hitFlashTimer = 0.14;
          a.velocity.scale(0.55); // satisfying follow-through slowdown
          stats.shovesLanded++;
          _hitstopTimer = 0.042;
          _triggerShake(0.18, 7.2);
          if (hapticsNotifier.value) HapticFeedback.mediumImpact();
          _particles.spawnCollisionSparks(midX, midY, a.team.glow, count: 14, power: 1.25);
          _callouts.add(
            FloatingCallout(
              text: 'SHOVE!',
              x: midX,
              y: midY - 24,
              color: a.team.glow,
              scale: 0.98,
            ),
          );
        }
        if (bShovesA) {
          b.dashHitIds.add(a.id);
          final push = b.profile.shovePower / a.profile.mass;
          a.velocity.addScaled(normal, -push);
          a.knockbackTimer = 0.56;
          a.hitFlashTimer = 0.14;
          b.velocity.scale(0.55);
          stats.shovesLanded++;
          _hitstopTimer = 0.042;
          _triggerShake(0.18, 7.2);
          if (hapticsNotifier.value) HapticFeedback.mediumImpact();
          _particles.spawnCollisionSparks(midX, midY, b.team.glow, count: 14, power: 1.25);
          _callouts.add(
            FloatingCallout(
              text: 'SHOVE!',
              x: midX,
              y: midY - 24,
              color: b.team.glow,
              scale: 0.98,
            ),
          );
        }

        if (!aShovesB && !bShovesA && velAlongNormal < -140) {
          _particles.spawnCollisionSparks(midX, midY, const Color(0xFFFFEE88), count: 7, power: 0.72);
          if ((a.isHuman || b.isHuman) && hapticsNotifier.value) {
            HapticFeedback.selectionClick();
          }
        }
      }
    }
  }

  void _checkRingOuts() {
    for (final f in fighters) {
      if (!f.isActive) continue;
      if (f.position.length > arenaRadius + knockOutBuffer) {
        final outDir = f.position.length2 > 1 ? f.position.normalized() : Vector2(1, 0);
        f.eliminate(outDir);
        if (f.team == TeamSide.blue) {
          stats.redKos++;
        } else {
          stats.blueKos++;
        }
        _particles.spawnRingOutBurst(f.position.x, f.position.y, f.team.primary);
        _callouts.add(
          FloatingCallout(
            text: 'EVICTED!',
            x: f.position.x.clamp(-arenaRadius * 0.85, arenaRadius * 0.85),
            y: f.position.y.clamp(-arenaRadius * 0.85, arenaRadius * 0.85) - 18,
            color: const Color(0xFFFF6E6E),
            scale: 1.25,
            duration: 1.0,
          ),
        );
        _triggerShake(0.32, 11.5);
        _hitstopTimer = 0.055;
        if (hapticsNotifier.value) HapticFeedback.heavyImpact();
      }
    }

    final blueAlive = fighters.any((f) => f.team == TeamSide.blue && f.isActive);
    final redAlive = fighters.any((f) => f.team == TeamSide.red && f.isActive);

    if (!blueAlive || !redAlive) {
      if (blueAlive && !redAlive) {
        stats.blueScore++;
        blueScoreNotifier.value = stats.blueScore;
        bannerNotifier.value = 'BLUE KO!';
        bannerColorNotifier.value = TeamSide.blue.glow;
      } else if (redAlive && !blueAlive) {
        stats.redScore++;
        redScoreNotifier.value = stats.redScore;
        bannerNotifier.value = 'RED KO!';
        bannerColorNotifier.value = TeamSide.red.glow;
      } else {
        bannerNotifier.value = 'DOUBLE KO!';
        bannerColorNotifier.value = const Color(0xFFFFD64D);
      }
      _phaseTimer = 1.45;
      _setPhase(MatchPhase.roundOver);
    }
  }

  @override
  void render(Canvas canvas) {
    final screenSize = Size(size.x, size.y);
    _arenaRenderer.renderStudioBackdrop(canvas, screenSize, _worldTime);

    // Compute dynamic hazard ring danger intensity & warning arc angles
    double hazardIntensity = 0;
    final dangerAngles = <double>[];
    for (final f in fighters) {
      if (!f.isActive) continue;
      final d = f.position.length;
      if (d > arenaRadius * 0.72) {
        final t = ((d - arenaRadius * 0.72) / (arenaRadius * 0.28)).clamp(0.0, 1.0);
        if (t > hazardIntensity) hazardIntensity = t;
        dangerAngles.add(math.atan2(f.position.y, f.position.x));
      }
    }

    // Apply subtle screen shake
    double sx = 0, sy = 0;
    if (_shakeTimer > 0) {
      final s = _shakeStrength * (_shakeTimer / 0.25).clamp(0.0, 1.0);
      sx = (_rng.nextDouble() - 0.5) * 2 * s;
      sy = (_rng.nextDouble() - 0.5) * 2 * s;
    }

    canvas.save();
    canvas.translate(_arenaScreenCenter.dx + sx, _arenaScreenCenter.dy + sy);
    canvas.scale(_arenaScale);

    _arenaRenderer.renderArena(
      canvas,
      _worldTime,
      hazardIntensity: hazardIntensity,
      dangerAngles: dangerAngles,
    );

    // Shockwaves beneath fighters
    for (final sw in _shockwaves) {
      sw.render(canvas);
    }

    // Eliminated fighters render slightly behind active fighters
    for (final f in fighters) {
      if (f.state == FighterState.eliminated) {
        f.render(canvas, _worldTime, arenaRadius);
      }
    }
    for (final f in fighters) {
      if (f.state == FighterState.active) {
        f.render(canvas, _worldTime, arenaRadius);
      }
    }

    // Particles above fighters
    _particles.render(canvas);

    // Callouts on top of world
    for (final c in _callouts) {
      c.render(canvas);
    }

    canvas.restore();

    // Render Flame touch control children (JoystickComponent + circular buttons)
    super.render(canvas);
  }
}
