import 'dart:math' as math;
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/fighter_profile.dart';
import '../models/game_config.dart';
import '../net/lan_multiplayer.dart';
import 'ai/bot_brain.dart';
import 'components/arena_background.dart';
import 'components/fighter_component.dart';
import 'components/floating_callout.dart';
import 'components/particle_fx.dart';
import 'components/shockwave_component.dart';
import 'components/touch_controls.dart';

enum MatchPhase { countdown, playing, roundOver, matchOver, paused }

class _PendingMagnetPulse {
  final FighterEntity owner;
  final double x;
  final double y;
  final double radius;
  final double force;
  double timer = 0.28;

  _PendingMagnetPulse({
    required this.owner,
    required this.x,
    required this.y,
    required this.radius,
    required this.force,
  });
}

class TaskClashGame extends FlameGame with KeyboardEvents {
  final MatchConfig config;
  final VoidCallback onExitHome;
  final LanSession? lanSession;

  static const double arenaRadius = 215.0;
  static const double knockOutBuffer = FighterEntity.baseRadius * 0.42;

  late final ArenaRenderer _arenaRenderer;
  final ParticleFxManager _particles = ParticleFxManager();
  final List<ShockwaveFx> _shockwaves = [];
  final List<FloatingCallout> _callouts = [];
  final List<_PendingMagnetPulse> _magnetPulses = [];
  final List<FighterEntity> fighters = [];

  final MatchStats stats = MatchStats();

  // Notifiers consumed by Flutter overlays
  final ValueNotifier<MatchPhase> phaseNotifier = ValueNotifier(MatchPhase.countdown);
  final ValueNotifier<int> blueScoreNotifier = ValueNotifier(0);
  final ValueNotifier<int> redScoreNotifier = ValueNotifier(0);
  final ValueNotifier<int> roundNotifier = ValueNotifier(1);
  final ValueNotifier<String> bannerNotifier = ValueNotifier('3');
  final ValueNotifier<Color> bannerColorNotifier = ValueNotifier(const Color(0xFFFFD64D));
  final ValueNotifier<bool> hapticsNotifier;
  final ValueNotifier<String?> disconnectMessageNotifier = ValueNotifier(null);

  // Controls
  FloatingJoystickZone? _p1Joystick;
  ActionCircleButton? _p1ShoveBtn;
  ActionCircleButton? _p1PowerBtn;

  FloatingJoystickZone? _p2Joystick;
  ActionCircleButton? _p2ShoveBtn;
  ActionCircleButton? _p2PowerBtn;

  // Remote client input buffer (used on LAN host)
  final Vector2 _remoteInput = Vector2.zero();
  double _netSyncAccum = 0;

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
    this.lanSession,
  }) : hapticsNotifier = ValueNotifier(config.hapticsEnabled) {
    _arenaRenderer = ArenaRenderer(arenaRadius: arenaRadius);
  }

  bool get isSplit2P => config.controlScheme == ControlScheme.splitTwoPlayer;
  bool get isLan => config.controlScheme == ControlScheme.lanMultiplayer && lanSession != null;
  bool get isLanHost => isLan && config.networkRole == NetworkRole.host;
  bool get isLanClient => isLan && config.networkRole == NetworkRole.client;

  int get localPlayerSlot => isLanClient ? 1 : 0;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _buildControls();
    _spawnRoster();
    if (isLanClient) {
      _setPhase(MatchPhase.countdown);
      bannerNotifier.value = 'SYNCING...';
      bannerColorNotifier.value = const Color(0xFF42F5FF);
    } else {
      startNewMatch();
    }
  }

  /// Called by the shell when a LAN message arrives.
  void handleNetworkMessage(Map<String, dynamic> msg) {
    final type = msg['t'] as String?;
    if (type == null) return;

    if (isLanHost) {
      switch (type) {
        case 'in':
          _remoteInput.setValues(
            ((msg['x'] as num?) ?? 0).toDouble().clamp(-1.0, 1.0),
            ((msg['y'] as num?) ?? 0).toDouble().clamp(-1.0, 1.0),
          );
          if (msg['s'] == true) _triggerHumanAction(1, isPower: false, fromRemote: true);
          if (msg['p'] == true) _triggerHumanAction(1, isPower: true, fromRemote: true);
          break;
        case 'em':
          final id = (msg['id'] as String?) ?? 'gg';
          _showEmoteLocal(1, id);
          break;
        case 'rematch':
          startNewMatch();
          break;
      }
      return;
    }

    if (isLanClient) {
      switch (type) {
        case 'st':
          _applySnapshot(msg);
          break;
        case 'fx':
          _applyNetworkFx(msg);
          break;
        case 'em':
          final slot = (msg['slot'] as int?) ?? 0;
          final id = (msg['id'] as String?) ?? 'gg';
          _showEmoteLocal(slot, id);
          break;
      }
    }
  }

  void handlePeerDisconnected(String reason) {
    disconnectMessageNotifier.value = reason;
    _setPhase(MatchPhase.paused);
  }

  void _buildControls() {
    if (_controlsReady) return;
    _controlsReady = true;

    final p1Profile = FighterProfile.byId(config.p1ProfileId);
    final p2Profile = FighterProfile.byId(config.p2ProfileId);

    final localProfile = isLanClient ? p2Profile : p1Profile;
    final localTeam = isLanClient
        ? TeamSide.red
        : (isSplit2P ? TeamSide.blue : config.p1Team);

    _p1Joystick = FloatingJoystickZone(
      color: localTeam.glow,
      badgeLabel: isSplit2P ? 'P1 MOVE' : (isLan ? (isLanHost ? 'HOST' : 'YOU') : null),
    );
    _p1ShoveBtn = ActionCircleButton(
      kind: ActionButtonKind.shove,
      color: const Color(0xFF42F5FF),
      label: 'SHOVE',
      onPressed: () => _handleLocalAction(isPower: false),
      readyFractionProvider: () => _humanBySlot(localPlayerSlot)?.shoveReadyFraction ?? 0,
      remainingSecondsProvider: () => _humanBySlot(localPlayerSlot)?.shoveTimer ?? 0,
    );
    _p1PowerBtn = ActionCircleButton(
      kind: ActionButtonKind.micDrop,
      color: localProfile.accent,
      label: localProfile.powerShort,
      onPressed: () => _handleLocalAction(isPower: true),
      readyFractionProvider: () => _humanBySlot(localPlayerSlot)?.powerReadyFraction ?? 0,
      remainingSecondsProvider: () => _humanBySlot(localPlayerSlot)?.powerTimer ?? 0,
    );

    add(_p1Joystick!);
    add(_p1ShoveBtn!);
    add(_p1PowerBtn!);

    if (isSplit2P) {
      _p2Joystick = FloatingJoystickZone(
        color: TeamSide.red.glow,
        badgeLabel: 'P2 MOVE',
      );
      _p2ShoveBtn = ActionCircleButton(
        kind: ActionButtonKind.shove,
        color: const Color(0xFFFF7A91),
        label: 'SHOVE',
        onPressed: () => _triggerHumanAction(1, isPower: false),
        readyFractionProvider: () => _humanBySlot(1)?.shoveReadyFraction ?? 0,
        remainingSecondsProvider: () => _humanBySlot(1)?.shoveTimer ?? 0,
      );
      _p2PowerBtn = ActionCircleButton(
        kind: ActionButtonKind.micDrop,
        color: p2Profile.accent,
        label: p2Profile.powerShort,
        onPressed: () => _triggerHumanAction(1, isPower: true),
        readyFractionProvider: () => _humanBySlot(1)?.powerReadyFraction ?? 0,
        remainingSecondsProvider: () => _humanBySlot(1)?.powerTimer ?? 0,
      );

      add(_p2Joystick!);
      add(_p2ShoveBtn!);
      add(_p2PowerBtn!);
    }

    _layoutArenaAndControls();
  }

  void _handleLocalAction({required bool isPower}) {
    if (isLanClient) {
      if (_phase != MatchPhase.playing) return;
      final input = _combinedLocalInput(0);
      lanSession?.send({
        't': 'in',
        'x': double.parse(input.x.toStringAsFixed(3)),
        'y': double.parse(input.y.toStringAsFixed(3)),
        's': !isPower,
        'p': isPower,
      });
      if (hapticsNotifier.value) HapticFeedback.lightImpact();
      return;
    }
    _triggerHumanAction(0, isPower: isPower);
  }

  /// Sends a live quick-emote reaction above the player's fighter!
  void sendEmote(String emoteId, {int? slotOverride}) {
    final slot = slotOverride ?? localPlayerSlot;
    _showEmoteLocal(slot, emoteId);
    stats.emotesSent++;
    if (hapticsNotifier.value) HapticFeedback.selectionClick();
    if (isLan) {
      lanSession?.send({'t': 'em', 'slot': slot, 'id': emoteId});
    }
  }

  void _showEmoteLocal(int slot, String emoteId) {
    final f = _humanBySlot(slot);
    if (f == null) return;
    f.showEmote(QuickEmote.byId(emoteId));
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
      final micR = (h * 0.118).clamp(33.0, 50.0);
      _p1ShoveBtn?.layoutButton(
        center: Vector2(w - shoveR - math.max(22, w * 0.045), h - shoveR - math.max(22, h * 0.065)),
        newRadius: shoveR,
      );
      _p1PowerBtn?.layoutButton(
        center: Vector2(w - shoveR * 2.55 - math.max(26, w * 0.048), h - micR - math.max(18, h * 0.055)),
        newRadius: micR,
      );
    } else {
      final joyR = (h * 0.128).clamp(34.0, 52.0);
      final btnR = (h * 0.105).clamp(29.0, 44.0);
      final sideW = (w * 0.255).clamp(150.0, 290.0);
      final joyTop = h * 0.40;
      final joyH = h - joyTop;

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
      _p1PowerBtn?.layoutButton(
        center: Vector2(btnR * 3.1 + math.max(18, w * 0.026), h * 0.28),
        newRadius: btnR * 0.94,
      );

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
      _p2PowerBtn?.layoutButton(
        center: Vector2(w - btnR * 3.1 - math.max(18, w * 0.026), h * 0.28),
        newRadius: btnR * 0.94,
      );
    }
  }

  void toggleHaptics() {
    hapticsNotifier.value = !hapticsNotifier.value;
    if (hapticsNotifier.value) HapticFeedback.selectionClick();
  }

  void togglePause() {
    if (_phase == MatchPhase.matchOver || isLanClient) return;
    if (_phase == MatchPhase.paused) {
      _setPhase(_resumePhase);
    } else {
      _resumePhase = _phase;
      _setPhase(MatchPhase.paused);
    }
  }

  void startNewMatch() {
    if (isLanClient) {
      lanSession?.send({'t': 'rematch'});
      return;
    }
    stats.reset();
    blueScoreNotifier.value = 0;
    redScoreNotifier.value = 0;
    roundNotifier.value = 1;
    _spawnRoster();
    _startRound();
    if (isLanHost) _sendSnapshot();
  }

  void _spawnRoster() {
    fighters.clear();
    final usedIds = <String>{};

    final p1Team = (isSplit2P || isLan) ? TeamSide.blue : config.p1Team;
    final p1Profile = FighterProfile.byId(config.p1ProfileId);
    usedIds.add(p1Profile.id);

    fighters.add(
      FighterEntity(
        id: 'p1',
        tag: (isSplit2P || isLan) ? p1Profile.shortTag : 'YOU',
        team: p1Team,
        profile: p1Profile,
        isHuman: true,
        playerSlot: 0,
      ),
    );

    if (isSplit2P || isLan) {
      final p2Profile = FighterProfile.byId(config.p2ProfileId);
      usedIds.add(p2Profile.id);
      fighters.add(
        FighterEntity(
          id: 'p2',
          tag: isSplit2P ? 'P2 ${p2Profile.shortTag}' : p2Profile.shortTag,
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
          tag: allyProfile.shortTag,
          team: p1Team,
          profile: allyProfile,
          isHuman: false,
        ),
      );

      final rival2Profile = _pickBotProfile(usedIds);
      fighters.add(
        FighterEntity(
          id: 'ai_r2',
          tag: rival2Profile.shortTag,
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
    _magnetPulses.clear();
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

  void _triggerHumanAction(int slot, {required bool isPower, bool fromRemote = false}) {
    if (_phase != MatchPhase.playing) return;
    final f = _humanBySlot(slot);
    if (f == null || !f.isActive) return;
    if (isPower) {
      _trySpecialPower(f);
    } else {
      _tryShoveDash(f, haptic: !fromRemote);
    }
  }

  void _tryShoveDash(FighterEntity f, {bool haptic = true}) {
    if (!f.canShove) return;
    final dir = f.facing.length2 > 0.001 ? f.facing.normalized() : Vector2(1, 0);
    f.velocity.setFrom(dir * f.profile.dashSpeed);
    f.dashTimer = 0.22;
    f.shoveTimer = f.profile.shoveCooldown;
    f.dashHitIds.clear();
    if (f.isHuman && haptic && hapticsNotifier.value) {
      HapticFeedback.lightImpact();
    }
    for (int i = 0; i < 6; i++) {
      _particles.spawnDashTrail(f.position.x, f.position.y, dir.x, dir.y, f.team.glow);
    }
  }

  void _trySpecialPower(FighterEntity f) {
    if (!f.canPower) return;
    f.powerTimer = f.profile.powerCooldown;
    stats.powersUsed++;

    final p = f.profile;
    final facingAngle = math.atan2(f.facing.y, f.facing.x);
    final dirFacing = f.facing.length2 > 0.001 ? f.facing.normalized() : Vector2(1, 0);

    _emitShockwave(f.position.x, f.position.y, p.powerRadius, p.accent, p.specialPower, facingAngle);
    _emitCallout('${p.powerName}!', f.position.x, f.position.y - 34, p.accent, 0.96);

    bool hitAnyone = false;

    switch (p.specialPower) {
      case SpecialPower.clutchEmp:
        // ScoutOP: sharp radial EMP blast that slows & disrupts hit rivals
        for (final other in fighters) {
          if (!other.isActive || other.id == f.id || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= p.powerRadius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
            _applyKnockback(other, dir, p.powerForce * 0.85, stunSlow: 1.75);
            _emitSparks(other.position.x, other.position.y, p.accent, 12, 1.15);
            hitAnyone = true;
          }
        }
        break;

      case SpecialPower.bassDrop:
        // MC Stan: massive double shockwave blast for dramatic ring-outs
        for (final other in fighters) {
          if (!other.isActive || other.id == f.id || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= p.powerRadius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
            final falloff = (1.0 - (dist / (p.powerRadius + other.radius)) * 0.35).clamp(0.60, 1.0);
            _applyKnockback(other, dir, p.powerForce * falloff);
            _emitSparks(other.position.x, other.position.y, p.accent, 14, 1.3);
            hitAnyone = true;
          }
        }
        break;

      case SpecialPower.cipherRush:
        // Yung Dsa: blazing armored dash surge knocking aside everyone in radius
        f.armorTimer = 0.85;
        f.dashTimer = 0.30;
        f.dashHitIds.clear();
        f.velocity.setFrom(dirFacing * (p.dashSpeed * 1.12));
        for (final other in fighters) {
          if (!other.isActive || other.id == f.id || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= p.powerRadius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : dirFacing;
            _applyKnockback(other, dir, p.powerForce * 0.9);
            _emitSparks(other.position.x, other.position.y, p.accent, 10, 1.15);
            hitAnyone = true;
          }
        }
        break;

      case SpecialPower.magnetCharm:
        // Qazi: pulls rivals in, then 0.28s later flings them explosively outward!
        for (final other in fighters) {
          if (!other.isActive || other.id == f.id || other.team == f.team) continue;
          final diff = f.position - other.position;
          final dist = diff.length;
          if (dist <= p.powerRadius + other.radius) {
            final dirToSelf = dist > 0.001 ? diff / dist : Vector2(1, 0);
            _applyKnockback(other, dirToSelf, 265);
            hitAnyone = true;
          }
        }
        _magnetPulses.add(
          _PendingMagnetPulse(
            owner: f,
            x: f.position.x,
            y: f.position.y,
            radius: p.powerRadius * 0.92,
            force: p.powerForce,
          ),
        );
        break;

      case SpecialPower.roastWave:
        // Munawar: long directional forward cone shockwave + slow
        for (final other in fighters) {
          if (!other.isActive || other.id == f.id || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= p.powerRadius + other.radius && dist > 0.5) {
            final dir = diff / dist;
            if (dir.dot(dirFacing) >= 0.42) {
              _applyKnockback(other, dir, p.powerForce, stunSlow: 1.35);
              _emitCallout('ROASTED!', other.position.x, other.position.y - 26, p.accent, 0.9);
              _emitSparks(other.position.x, other.position.y, p.accent, 10, 1.1);
              hitAnyone = true;
            }
          }
        }
        break;

      case SpecialPower.systummSlam:
        // Elvish: heavy seismic slam + brief knockback immunity shield
        f.armorTimer = 1.45;
        for (final other in fighters) {
          if (!other.isActive || other.id == f.id || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= p.powerRadius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
            _applyKnockback(other, dir, p.powerForce);
            _emitSparks(other.position.x, other.position.y, p.accent, 14, 1.25);
            hitAnyone = true;
          }
        }
        break;

      case SpecialPower.starlightSpin:
        // Hina: whirling tornado aura that deflects dashes & flings nearby rivals
        f.spinAuraTimer = 1.35;
        for (final other in fighters) {
          if (!other.isActive || other.id == f.id || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= p.powerRadius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
            final tangent = Vector2(-dir.y, dir.x);
            final fling = (dir * 0.72 + tangent * 0.68).normalized();
            _applyKnockback(other, fling, p.powerForce);
            _emitSparks(other.position.x, other.position.y, p.accent, 12, 1.2);
            hitAnyone = true;
          }
        }
        break;

      case SpecialPower.turboBounce:
        // Abdu: ultra-fast hyper dash + pinball burst around him
        f.dashTimer = 0.28;
        f.dashHitIds.clear();
        f.velocity.setFrom(dirFacing * (p.dashSpeed * 1.18));
        for (final other in fighters) {
          if (!other.isActive || other.id == f.id || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= p.powerRadius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : dirFacing;
            _applyKnockback(other, dir, p.powerForce);
            _emitSparks(other.position.x, other.position.y, p.accent, 12, 1.15);
            hitAnyone = true;
          }
        }
        break;
    }

    if (hitAnyone) {
      _hitstopTimer = 0.048;
      _triggerShake(0.26, 10.0);
      if (hapticsNotifier.value) HapticFeedback.mediumImpact();
      if (!f.isHuman && _rng.nextDouble() < 0.38) {
        final pick = QuickEmote.list[_rng.nextInt(QuickEmote.list.length)];
        f.showEmote(pick);
      }
    } else {
      _triggerShake(0.14, 4.5);
      if (f.isHuman && hapticsNotifier.value) HapticFeedback.lightImpact();
    }
  }

  void _applyKnockback(FighterEntity target, Vector2 dir, double rawForce, {double stunSlow = 0}) {
    if (target.isArmored) {
      target.hitFlashTimer = 0.09;
      _emitCallout('BLOCKED!', target.position.x, target.position.y - 24, const Color(0xFFFFD84D), 0.85);
      return;
    }
    final impulse = rawForce / target.profile.mass;
    target.velocity.add(dir * impulse);
    target.knockbackTimer = 0.56;
    target.hitFlashTimer = 0.16;
    if (stunSlow > 0) {
      target.slowTimer = math.max(target.slowTimer, stunSlow);
    }
  }

  void _emitShockwave(double x, double y, double radius, Color color, SpecialPower kind, double angle) {
    _shockwaves.add(ShockwaveFx(x: x, y: y, maxRadius: radius, color: color, kind: kind, angle: angle));
    if (isLanHost) {
      lanSession?.send({
        't': 'fx',
        'k': 'sw',
        'x': x.roundToDouble(),
        'y': y.roundToDouble(),
        'r': radius.roundToDouble(),
        'c': color.toARGB32(),
        'p': kind.index,
        'a': double.parse(angle.toStringAsFixed(2)),
      });
    }
  }

  void _emitCallout(String text, double x, double y, Color color, double scale) {
    _callouts.add(FloatingCallout(text: text, x: x, y: y, color: color, scale: scale));
    if (isLanHost) {
      lanSession?.send({
        't': 'fx',
        'k': 'co',
        'txt': text,
        'x': x.roundToDouble(),
        'y': y.roundToDouble(),
        'c': color.toARGB32(),
        'sc': scale,
      });
    }
  }

  void _emitSparks(double x, double y, Color color, int count, double power) {
    _particles.spawnCollisionSparks(x, y, color, count: count, power: power);
    if (isLanHost) {
      lanSession?.send({
        't': 'fx',
        'k': 'sp',
        'x': x.roundToDouble(),
        'y': y.roundToDouble(),
        'c': color.toARGB32(),
        'n': count,
        'pw': power,
      });
    }
  }

  void _applyNetworkFx(Map<String, dynamic> msg) {
    final kind = msg['k'] as String?;
    if (kind == 'sw') {
      final pIdx = ((msg['p'] as int?) ?? 0).clamp(0, SpecialPower.values.length - 1);
      _shockwaves.add(ShockwaveFx(
        x: ((msg['x'] as num?) ?? 0).toDouble(),
        y: ((msg['y'] as num?) ?? 0).toDouble(),
        maxRadius: ((msg['r'] as num?) ?? 110).toDouble(),
        color: Color((msg['c'] as int?) ?? 0xFFFFD84D),
        kind: SpecialPower.values[pIdx],
        angle: ((msg['a'] as num?) ?? 0).toDouble(),
      ));
      _triggerShake(0.18, 6.5);
    } else if (kind == 'co') {
      _callouts.add(FloatingCallout(
        text: (msg['txt'] as String?) ?? '',
        x: ((msg['x'] as num?) ?? 0).toDouble(),
        y: ((msg['y'] as num?) ?? 0).toDouble(),
        color: Color((msg['c'] as int?) ?? 0xFFFFD84D),
        scale: ((msg['sc'] as num?) ?? 1.0).toDouble(),
      ));
    } else if (kind == 'sp') {
      _particles.spawnCollisionSparks(
        ((msg['x'] as num?) ?? 0).toDouble(),
        ((msg['y'] as num?) ?? 0).toDouble(),
        Color((msg['c'] as int?) ?? 0xFFFFD84D),
        count: (msg['n'] as int?) ?? 10,
        power: ((msg['pw'] as num?) ?? 1.0).toDouble(),
      );
    } else if (kind == 'ko') {
      _particles.spawnRingOutBurst(
        ((msg['x'] as num?) ?? 0).toDouble(),
        ((msg['y'] as num?) ?? 0).toDouble(),
        Color((msg['c'] as int?) ?? 0xFFFF4263),
      );
      _triggerShake(0.32, 11.0);
      if (hapticsNotifier.value) HapticFeedback.heavyImpact();
    }
  }

  void _sendSnapshot() {
    if (!isLanHost) return;
    lanSession?.send({
      't': 'st',
      'ph': _phase.index,
      'b': stats.blueScore,
      'r': stats.redScore,
      'rn': stats.roundNumber,
      'sh': stats.shovesLanded,
      'pw': stats.powersUsed,
      'bn': bannerNotifier.value,
      'bc': bannerColorNotifier.value.toARGB32(),
      'w': stats.winner?.index,
      'fs': fighters.map((f) => [
        double.parse(f.position.x.toStringAsFixed(1)),
        double.parse(f.position.y.toStringAsFixed(1)),
        double.parse(f.facing.x.toStringAsFixed(2)),
        double.parse(f.facing.y.toStringAsFixed(2)),
        f.state.index,
        double.parse(f.shoveTimer.toStringAsFixed(2)),
        double.parse(f.powerTimer.toStringAsFixed(2)),
        f.isDashing ? 1 : 0,
        f.isArmored ? 1 : 0,
        f.isSlowed ? 1 : 0,
        f.isSpinningAura ? 1 : 0,
        double.parse(f.eliminationAge.toStringAsFixed(2)),
        double.parse(f.spinAngle.toStringAsFixed(2)),
      ]).toList(),
    });
  }

  void _applySnapshot(Map<String, dynamic> msg) {
    final phIdx = ((msg['ph'] as int?) ?? 0).clamp(0, MatchPhase.values.length - 1);
    final nextPhase = MatchPhase.values[phIdx];
    if (nextPhase != _phase) {
      _setPhase(nextPhase);
    }
    stats.blueScore = (msg['b'] as int?) ?? stats.blueScore;
    stats.redScore = (msg['r'] as int?) ?? stats.redScore;
    stats.roundNumber = (msg['rn'] as int?) ?? stats.roundNumber;
    stats.shovesLanded = (msg['sh'] as int?) ?? stats.shovesLanded;
    stats.powersUsed = (msg['pw'] as int?) ?? stats.powersUsed;
    final wIdx = msg['w'] as int?;
    stats.winner = wIdx != null ? TeamSide.values[wIdx.clamp(0, 1)] : null;

    blueScoreNotifier.value = stats.blueScore;
    redScoreNotifier.value = stats.redScore;
    roundNotifier.value = stats.roundNumber;
    bannerNotifier.value = (msg['bn'] as String?) ?? '';
    bannerColorNotifier.value = Color((msg['bc'] as int?) ?? 0xFFFFD64D);

    final fs = msg['fs'];
    if (fs is List) {
      for (int i = 0; i < fs.length && i < fighters.length; i++) {
        final row = fs[i];
        if (row is List && row.length >= 13) {
          final f = fighters[i];
          f.position.setValues((row[0] as num).toDouble(), (row[1] as num).toDouble());
          f.facing.setValues((row[2] as num).toDouble(), (row[3] as num).toDouble());
          f.state = FighterState.values[(row[4] as int).clamp(0, 1)];
          f.shoveTimer = (row[5] as num).toDouble();
          f.powerTimer = (row[6] as num).toDouble();
          f.dashTimer = (row[7] as int) == 1 ? 0.1 : 0;
          f.armorTimer = (row[8] as int) == 1 ? 0.1 : 0;
          f.slowTimer = (row[9] as int) == 1 ? 0.1 : 0;
          f.spinAuraTimer = (row[10] as int) == 1 ? 0.1 : 0;
          f.eliminationAge = (row[11] as num).toDouble();
          f.spinAngle = (row[12] as num).toDouble();
        }
      }
    }
  }

  void _triggerShake(double duration, double strength) {
    _shakeTimer = math.max(_shakeTimer, duration);
    _shakeStrength = math.max(_shakeStrength, strength);
  }

  Vector2 _combinedLocalInput(int slot) {
    final stick = slot == 0
        ? (_p1Joystick?.input ?? Vector2.zero())
        : (_p2Joystick?.input ?? Vector2.zero());
    final kb = _keyboardInputForSlot(slot);
    return stick.length2 > 0.01 ? stick : kb;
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
        _handleLocalAction(isPower: false);
      } else if (event.logicalKey == LogicalKeyboardKey.keyE) {
        _handleLocalAction(isPower: true);
      } else if (isSplit2P && event.logicalKey == LogicalKeyboardKey.enter) {
        _triggerHumanAction(1, isPower: false);
      } else if (isSplit2P && event.logicalKey == LogicalKeyboardKey.shiftRight) {
        _triggerHumanAction(1, isPower: true);
      }
    }
    return KeyEventResult.handled;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final stepDt = dt.clamp(0.0, 0.05);
    _worldTime += stepDt;

    if (_shakeTimer > 0) {
      _shakeTimer = math.max(0, _shakeTimer - stepDt);
    }

    // Tick emote bubbles even during countdown/round end
    for (final f in fighters) {
      if (f.emoteTimer > 0) f.emoteTimer = math.max(0, f.emoteTimer - stepDt);
    }

    // LAN client just sends local input and renders authoritative state snapshots
    if (isLanClient) {
      _updateFx(stepDt);
      _netSyncAccum += stepDt;
      if (_netSyncAccum >= 0.033 && _phase == MatchPhase.playing) {
        _netSyncAccum = 0;
        final input = _combinedLocalInput(0);
        lanSession?.send({
          't': 'in',
          'x': double.parse(input.x.toStringAsFixed(3)),
          'y': double.parse(input.y.toStringAsFixed(3)),
        });
      }
      return;
    }

    if (_phase == MatchPhase.paused) return;

    if (_hitstopTimer > 0) {
      _hitstopTimer = math.max(0, _hitstopTimer - stepDt);
      _updateFx(stepDt * 0.45);
      return;
    }

    _updateFx(stepDt);
    _updateMagnetPulses(stepDt);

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
        for (final f in fighters) {
          if (f.isActive) {
            f.velocity.scale(math.exp(-5.0 * stepDt));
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

    if (isLanHost) {
      _netSyncAccum += stepDt;
      if (_netSyncAccum >= 0.033) {
        _netSyncAccum = 0;
        _sendSnapshot();
      }
    }
  }

  void _updateMagnetPulses(double dt) {
    for (int i = _magnetPulses.length - 1; i >= 0; i--) {
      final m = _magnetPulses[i];
      m.timer -= dt;
      if (m.timer <= 0) {
        _magnetPulses.removeAt(i);
        for (final other in fighters) {
          if (!other.isActive || other.team == m.owner.team) continue;
          final diff = other.position - Vector2(m.x, m.y);
          final dist = diff.length;
          if (dist <= m.radius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
            _applyKnockback(other, dir, m.force);
            _emitSparks(other.position.x, other.position.y, const Color(0xFFFF72D0), 12, 1.25);
          }
        }
        _triggerShake(0.20, 8.0);
      }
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
      if (f.powerTimer > 0) f.powerTimer = math.max(0, f.powerTimer - dt);
      if (f.dashTimer > 0) f.dashTimer = math.max(0, f.dashTimer - dt);
      if (f.knockbackTimer > 0) f.knockbackTimer = math.max(0, f.knockbackTimer - dt);
      if (f.hitFlashTimer > 0) f.hitFlashTimer = math.max(0, f.hitFlashTimer - dt);
      if (f.slowTimer > 0) f.slowTimer = math.max(0, f.slowTimer - dt);
      if (f.armorTimer > 0) f.armorTimer = math.max(0, f.armorTimer - dt);
      if (f.spinAuraTimer > 0) f.spinAuraTimer = math.max(0, f.spinAuraTimer - dt);

      Vector2 moveInput;
      if (f.isHuman) {
        if (isLanHost && f.playerSlot == 1) {
          moveInput = _remoteInput;
        } else {
          moveInput = _combinedLocalInput(f.playerSlot ?? 0);
        }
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
        if (decision.triggerPower) {
          _trySpecialPower(f);
        }
      }

      final speedMult = f.isSlowed ? 0.52 : 1.0;

      if (moveInput.length2 > 0.015) {
        final dir = moveInput.normalized();
        f.facing.setFrom(dir);
        if (!f.isDashing) {
          final controlFactor = f.knockbackTimer > 0 ? 0.50 : 1.0;
          final accel = (f.profile.maxSpeed * speedMult * 6.4) * controlFactor;
          f.velocity.add(moveInput * (accel * dt));
        }
        if (!f.isDashing && f.velocity.length > 105 && _rng.nextDouble() < 0.22) {
          _particles.spawnDust(f.position.x, f.position.y + 16, const Color(0xFF8BE2A8));
        }
      }

      final frictionRate = f.isDashing
          ? 2.2
          : (f.knockbackTimer > 0 ? 2.45 : (moveInput.length2 > 0.01 ? 4.8 : 7.0));
      f.velocity.scale(math.exp(-frictionRate * dt));

      final maxSpd = f.profile.maxSpeed * speedMult;
      if (!f.isDashing && f.knockbackTimer <= 0 && f.velocity.length > maxSpd) {
        f.velocity.scale(maxSpd / f.velocity.length);
      }

      if (f.isDashing && _rng.nextDouble() < 0.82) {
        final dir = f.velocity.length2 > 1 ? f.velocity.normalized() : f.facing;
        _particles.spawnDashTrail(f.position.x, f.position.y, dir.x, dir.y, f.profile.accent);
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

        a.position.addScaled(normal, -overlap * (invA / invSum));
        b.position.addScaled(normal, overlap * (invB / invSum));

        final relVel = b.velocity - a.velocity;
        final velAlongNormal = relVel.dot(normal);

        if (velAlongNormal < 0) {
          final restitution = (a.isDashing || b.isDashing || a.isSpinningAura || b.isSpinningAura)
              ? 1.22
              : 0.92;
          final jImpulse = -(1.0 + restitution) * velAlongNormal / invSum;
          if (!a.isArmored) a.velocity.addScaled(normal, -jImpulse * invA);
          if (!b.isArmored) b.velocity.addScaled(normal, jImpulse * invB);
        }

        final midX = (a.position.x + b.position.x) / 2;
        final midY = (a.position.y + b.position.y) / 2;

        final aShovesB = a.isDashing && !a.dashHitIds.contains(b.id) && a.team != b.team;
        final bShovesA = b.isDashing && !b.dashHitIds.contains(a.id) && a.team != b.team;

        if (aShovesB) {
          a.dashHitIds.add(b.id);
          if (b.isSpinningAura) {
            _applyKnockback(a, -normal, b.profile.shovePower * 1.15);
            _emitCallout('DEFLECT!', midX, midY - 26, b.profile.accent, 0.95);
          } else {
            _applyKnockback(b, normal, a.profile.shovePower);
            a.velocity.scale(0.55);
            stats.shovesLanded++;
            _hitstopTimer = 0.042;
            _triggerShake(0.18, 7.2);
            if (hapticsNotifier.value) HapticFeedback.mediumImpact();
            _emitSparks(midX, midY, a.team.glow, 14, 1.25);
            _emitCallout('SHOVE!', midX, midY - 24, a.team.glow, 0.98);
          }
        }
        if (bShovesA) {
          b.dashHitIds.add(a.id);
          if (a.isSpinningAura) {
            _applyKnockback(b, normal, a.profile.shovePower * 1.15);
            _emitCallout('DEFLECT!', midX, midY - 26, a.profile.accent, 0.95);
          } else {
            _applyKnockback(a, -normal, b.profile.shovePower);
            b.velocity.scale(0.55);
            stats.shovesLanded++;
            _hitstopTimer = 0.042;
            _triggerShake(0.18, 7.2);
            if (hapticsNotifier.value) HapticFeedback.mediumImpact();
            _emitSparks(midX, midY, b.team.glow, 14, 1.25);
            _emitCallout('SHOVE!', midX, midY - 24, b.team.glow, 0.98);
          }
        }

        if (!aShovesB && !bShovesA && velAlongNormal < -140) {
          _emitSparks(midX, midY, const Color(0xFFFFEE88), 7, 0.72);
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
        if (isLanHost) {
          lanSession?.send({
            't': 'fx',
            'k': 'ko',
            'x': f.position.x.roundToDouble(),
            'y': f.position.y.roundToDouble(),
            'c': f.team.primary.toARGB32(),
          });
        }
        _emitCallout(
          'EVICTED!',
          f.position.x.clamp(-arenaRadius * 0.85, arenaRadius * 0.85),
          f.position.y.clamp(-arenaRadius * 0.85, arenaRadius * 0.85) - 18,
          const Color(0xFFFF6E6E),
          1.25,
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

    for (final sw in _shockwaves) {
      sw.render(canvas);
    }
    for (final f in fighters) {
      if (f.state == FighterState.eliminated) f.render(canvas, _worldTime, arenaRadius);
    }
    for (final f in fighters) {
      if (f.state == FighterState.active) f.render(canvas, _worldTime, arenaRadius);
    }
    _particles.render(canvas);
    for (final c in _callouts) {
      c.render(canvas);
    }

    canvas.restore();

    super.render(canvas);
  }
}
