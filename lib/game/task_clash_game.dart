import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../audio/sound_manager.dart';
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
  ui.Image? _backdropImage;
  final ParticleFxManager _particles = ParticleFxManager();
  final List<ShockwaveFx> _shockwaves = [];
  final List<FloatingCallout> _callouts = [];
  final List<_PendingMagnetPulse> _magnetPulses = [];
  final List<FighterEntity> fighters = [];

  final MatchStats stats = MatchStats();

  final ValueNotifier<MatchPhase> phaseNotifier = ValueNotifier(MatchPhase.countdown);
  final ValueNotifier<int> blueScoreNotifier = ValueNotifier(0);
  final ValueNotifier<int> redScoreNotifier = ValueNotifier(0);
  final ValueNotifier<int> roundNotifier = ValueNotifier(1);
  final ValueNotifier<String> bannerNotifier = ValueNotifier('3');
  final ValueNotifier<Color> bannerColorNotifier = ValueNotifier(const Color(0xFFFFD64D));
  final ValueNotifier<bool> hapticsNotifier;
  final ValueNotifier<bool> sfxNotifier;
  final ValueNotifier<bool> voiceNotifier;
  final ValueNotifier<String?> disconnectMessageNotifier = ValueNotifier(null);

  // Controls
  FloatingJoystickZone? _p1Joystick;
  ActionCircleButton? _p1ShoveBtn;
  ActionCircleButton? _p1PowerBtn;
  ActionCircleButton? _p1UltBtn;

  FloatingJoystickZone? _p2Joystick;
  ActionCircleButton? _p2ShoveBtn;
  ActionCircleButton? _p2PowerBtn;
  ActionCircleButton? _p2UltBtn;

  final Vector2 _remoteInput = Vector2.zero();
  double _netSyncAccum = 0;
  int _lastCountdownTick = 4;

  final Set<LogicalKeyboardKey> _pressedKeys = {};

  double _worldTime = 0;
  double _phaseTimer = 0;
  double _hitstopTimer = 0;
  double _shakeTimer = 0;
  double _shakeStrength = 0;
  final math.Random _rng = math.Random();
  MatchPhase _phase = MatchPhase.countdown;
  MatchPhase _resumePhase = MatchPhase.playing;

  Offset _arenaScreenCenter = Offset.zero;
  double _arenaScale = 1.0;
  bool _controlsReady = false;

  TaskClashGame({
    required this.config,
    required this.onExitHome,
    this.lanSession,
  })  : hapticsNotifier = ValueNotifier(config.hapticsEnabled),
        sfxNotifier = ValueNotifier(config.sfxEnabled),
        voiceNotifier = ValueNotifier(config.voiceEnabled) {
    SoundManager.sfxEnabled = config.sfxEnabled;
    SoundManager.voiceEnabled = config.voiceEnabled;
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
    _loadBackdropImage();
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

  Future<void> _loadBackdropImage() async {
    try {
      final data = await rootBundle.load('assets/images/garden_stage_bg.jpg');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      _backdropImage = frame.image;
    } catch (_) {
      // Safe fallback gradient in headless tests or missing codec
    }
  }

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
          if (msg['s'] == true) _triggerHumanAction(1, action: 0, fromRemote: true);
          if (msg['p'] == true) _triggerHumanAction(1, action: 1, fromRemote: true);
          if (msg['u'] == true) _triggerHumanAction(1, action: 2, fromRemote: true);
          break;
        case 'em':
          final id = (msg['id'] as String?) ?? 'systumm';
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
          final id = (msg['id'] as String?) ?? 'systumm';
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
    final localTeam = isLanClient ? TeamSide.red : (isSplit2P ? TeamSide.blue : config.p1Team);

    _p1Joystick = FloatingJoystickZone(
      color: localTeam.glow,
      badgeLabel: isSplit2P ? 'P1 MOVE' : (isLan ? (isLanHost ? 'HOST' : 'YOU') : null),
    );
    _p1ShoveBtn = ActionCircleButton(
      kind: ActionButtonKind.shove,
      color: const Color(0xFF42F5FF),
      label: 'SHOVE',
      onPressed: () => _handleLocalAction(action: 0),
      readyFractionProvider: () => _humanBySlot(localPlayerSlot)?.shoveReadyFraction ?? 0,
      remainingSecondsProvider: () => _humanBySlot(localPlayerSlot)?.shoveTimer ?? 0,
    );
    _p1PowerBtn = ActionCircleButton(
      kind: ActionButtonKind.micDrop,
      color: localProfile.accent,
      label: localProfile.powerShort,
      onPressed: () => _handleLocalAction(action: 1),
      readyFractionProvider: () => _humanBySlot(localPlayerSlot)?.powerReadyFraction ?? 0,
      remainingSecondsProvider: () => _humanBySlot(localPlayerSlot)?.powerTimer ?? 0,
    );
    _p1UltBtn = ActionCircleButton(
      kind: ActionButtonKind.ultimate,
      color: const Color(0xFFFFD84D),
      label: localProfile.ultShort,
      onPressed: () => _handleLocalAction(action: 2),
      readyFractionProvider: () => _humanBySlot(localPlayerSlot)?.ultReadyFraction ?? 0,
      remainingSecondsProvider: () => _humanBySlot(localPlayerSlot)?.ultTimer ?? 0,
    );

    add(_p1Joystick!);
    add(_p1ShoveBtn!);
    add(_p1PowerBtn!);
    add(_p1UltBtn!);

    if (isSplit2P) {
      _p2Joystick = FloatingJoystickZone(color: TeamSide.red.glow, badgeLabel: 'P2 MOVE');
      _p2ShoveBtn = ActionCircleButton(
        kind: ActionButtonKind.shove,
        color: const Color(0xFFFF7A91),
        label: 'SHOVE',
        onPressed: () => _triggerHumanAction(1, action: 0),
        readyFractionProvider: () => _humanBySlot(1)?.shoveReadyFraction ?? 0,
        remainingSecondsProvider: () => _humanBySlot(1)?.shoveTimer ?? 0,
      );
      _p2PowerBtn = ActionCircleButton(
        kind: ActionButtonKind.micDrop,
        color: p2Profile.accent,
        label: p2Profile.powerShort,
        onPressed: () => _triggerHumanAction(1, action: 1),
        readyFractionProvider: () => _humanBySlot(1)?.powerReadyFraction ?? 0,
        remainingSecondsProvider: () => _humanBySlot(1)?.powerTimer ?? 0,
      );
      _p2UltBtn = ActionCircleButton(
        kind: ActionButtonKind.ultimate,
        color: const Color(0xFFFFD84D),
        label: p2Profile.ultShort,
        onPressed: () => _triggerHumanAction(1, action: 2),
        readyFractionProvider: () => _humanBySlot(1)?.ultReadyFraction ?? 0,
        remainingSecondsProvider: () => _humanBySlot(1)?.ultTimer ?? 0,
      );
      add(_p2Joystick!);
      add(_p2ShoveBtn!);
      add(_p2PowerBtn!);
      add(_p2UltBtn!);
    }

    _layoutArenaAndControls();
  }

  void _handleLocalAction({required int action}) {
    if (isLanClient) {
      if (_phase != MatchPhase.playing) return;
      final input = _combinedLocalInput(0);
      lanSession?.send({
        't': 'in',
        'x': double.parse(input.x.toStringAsFixed(3)),
        'y': double.parse(input.y.toStringAsFixed(3)),
        's': action == 0,
        'p': action == 1,
        'u': action == 2,
      });
      if (hapticsNotifier.value) HapticFeedback.lightImpact();
      return;
    }
    _triggerHumanAction(0, action: action);
  }

  void sendEmote(String emoteId, {int? slotOverride}) {
    final slot = slotOverride ?? localPlayerSlot;
    _showEmoteLocal(slot, emoteId);
    final emote = QuickEmote.byId(emoteId);
    final f = _humanBySlot(slot);
    if (f != null) {
      SoundManager.speak(
        emote.label,
        pitch: f.profile.voicePitch,
        rate: f.profile.voiceRate,
        force: true,
      );
    }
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

    final maxArenaW = isSplit2P ? size.x * 0.48 : size.x * 0.56;
    final maxArenaH = size.y * 0.80;
    final diameter = arenaRadius * 2 + 34;
    _arenaScale = (math.min(maxArenaW, maxArenaH) / diameter).clamp(0.45, 2.2);
    _arenaScreenCenter = Offset(size.x * 0.5, size.y * 0.54);

    if (!_controlsReady) return;

    final w = size.x;
    final h = size.y;
    final topPad = h * 0.14;

    if (!isSplit2P) {
      final joyR = (h * 0.142).clamp(38.0, 60.0);
      final zoneW = w * 0.42;
      final zoneH = h - topPad;
      _p1Joystick?.layoutZone(
        zonePos: Vector2(0, topPad),
        zoneSize: Vector2(zoneW, zoneH),
        restingCenterLocal: Vector2(w * 0.135, zoneH * 0.65),
        radius: joyR,
      );

      // Ergonomic right-thumb 3-button arc: SHOVE (big bottom-right), PWR (left), ULT (top)
      final shoveR = (h * 0.128).clamp(35.0, 54.0);
      final subR = (h * 0.100).clamp(28.0, 44.0);
      final rightX = w - shoveR - math.max(18, w * 0.036);
      final bottomY = h - shoveR - math.max(20, h * 0.06);

      _p1ShoveBtn?.layoutButton(center: Vector2(rightX, bottomY), newRadius: shoveR);
      _p1PowerBtn?.layoutButton(
        center: Vector2(rightX - shoveR * 2.02, bottomY + shoveR * 0.10),
        newRadius: subR,
      );
      _p1UltBtn?.layoutButton(
        center: Vector2(rightX - shoveR * 0.42, bottomY - shoveR * 2.02),
        newRadius: subR,
      );
    } else {
      final joyR = (h * 0.122).clamp(32.0, 50.0);
      final btnR = (h * 0.086).clamp(24.0, 38.0);
      final sideW = (w * 0.255).clamp(150.0, 290.0);
      final joyTop = h * 0.42;
      final joyH = h - joyTop;
      final btnY = h * 0.27;
      final gap = btnR * 2.22;

      // P1 Left edge
      _p1Joystick?.layoutZone(
        zonePos: Vector2(0, joyTop),
        zoneSize: Vector2(sideW, joyH),
        restingCenterLocal: Vector2(sideW * 0.48, joyH * 0.54),
        radius: joyR,
      );
      _p1ShoveBtn?.layoutButton(center: Vector2(btnR + 12, btnY), newRadius: btnR);
      _p1PowerBtn?.layoutButton(center: Vector2(btnR + 12 + gap, btnY), newRadius: btnR);
      _p1UltBtn?.layoutButton(center: Vector2(btnR + 12 + gap * 2, btnY), newRadius: btnR);

      // P2 Right edge
      _p2Joystick?.layoutZone(
        zonePos: Vector2(w - sideW, joyTop),
        zoneSize: Vector2(sideW, joyH),
        restingCenterLocal: Vector2(sideW * 0.52, joyH * 0.54),
        radius: joyR,
      );
      _p2ShoveBtn?.layoutButton(center: Vector2(w - btnR - 12, btnY), newRadius: btnR);
      _p2PowerBtn?.layoutButton(center: Vector2(w - btnR - 12 - gap, btnY), newRadius: btnR);
      _p2UltBtn?.layoutButton(center: Vector2(w - btnR - 12 - gap * 2, btnY), newRadius: btnR);
    }
  }

  void toggleHaptics() {
    hapticsNotifier.value = !hapticsNotifier.value;
    if (hapticsNotifier.value) HapticFeedback.selectionClick();
  }

  void toggleSfx() {
    sfxNotifier.value = !sfxNotifier.value;
    SoundManager.sfxEnabled = sfxNotifier.value;
    if (sfxNotifier.value) SoundManager.playSfx('tap');
  }

  void toggleVoice() {
    voiceNotifier.value = !voiceNotifier.value;
    SoundManager.voiceEnabled = voiceNotifier.value;
    if (!voiceNotifier.value) SoundManager.stopVoice();
  }

  void togglePause() {
    if (_phase == MatchPhase.matchOver || isLanClient) return;
    SoundManager.playSfx('tap');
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
    _lastCountdownTick = 4;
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

    // Round 1 intro spoken dialogue!
    if (stats.roundNumber == 1) {
      final p1 = _humanBySlot(localPlayerSlot);
      if (p1 != null) {
        p1.showDialogue(p1.profile.introLine);
        SoundManager.speak(
          p1.profile.introLine,
          pitch: p1.profile.voicePitch,
          rate: p1.profile.voiceRate,
          force: true,
        );
      }
    }

    _phaseTimer = 2.25;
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

  void _triggerHumanAction(int slot, {required int action, bool fromRemote = false}) {
    if (_phase != MatchPhase.playing) return;
    final f = _humanBySlot(slot);
    if (f == null || !f.isActive) return;
    switch (action) {
      case 0:
        _tryShoveDash(f, haptic: !fromRemote);
        break;
      case 1:
        _tryPowerAbility(f, isUlt: false);
        break;
      case 2:
        _tryPowerAbility(f, isUlt: true);
        break;
    }
  }

  void _tryShoveDash(FighterEntity f, {bool haptic = true}) {
    if (!f.canShove) return;
    final dir = f.facing.length2 > 0.001 ? f.facing.normalized() : Vector2(1, 0);
    f.velocity.setFrom(dir * f.profile.dashSpeed);
    f.dashTimer = 0.22;
    f.shoveTimer = f.profile.shoveCooldown;
    f.dashHitIds.clear();
    f.squash(1.24, 0.80);
    f.hop(85);
    SoundManager.playSfx('shove', volume: 0.72);
    if (f.isHuman && haptic && hapticsNotifier.value) {
      HapticFeedback.lightImpact();
    }
    for (int i = 0; i < 6; i++) {
      _particles.spawnDashTrail(f.position.x, f.position.y * ArenaRenderer.perspectiveY, dir.x, dir.y, f.team.glow);
    }
  }

  void _tryPowerAbility(FighterEntity f, {required bool isUlt}) {
    if (isUlt ? !f.canUlt : !f.canPower) return;

    final p = f.profile;
    final powerKind = isUlt ? p.ultimatePower : p.specialPower;
    final powerName = isUlt ? p.ultName : p.powerName;
    final radius = isUlt ? p.ultRadius : p.powerRadius;
    final force = isUlt ? p.ultForce : p.powerForce;
    final color = isUlt ? const Color(0xFFFFD84D) : p.accent;
    final dialogue = isUlt ? p.ultLine : p.powerLine;

    if (isUlt) {
      f.ultTimer = p.ultCooldown;
      stats.ultimatesUsed++;
      f.hop(150);
    } else {
      f.powerTimer = p.powerCooldown;
      stats.powersUsed++;
      f.hop(105);
    }
    f.squash(1.20, 0.84);
    f.showDialogue(dialogue, color: color);

    // Distinct SFX & voice line
    switch (powerKind) {
      case SpecialPower.bassDrop:
      case SpecialPower.dripNova:
      case SpecialPower.systummSlam:
      case SpecialPower.ironBhai:
        SoundManager.playSfx('power_bass', volume: 0.95);
        break;
      case SpecialPower.clutchEmp:
      case SpecialPower.sniperSnap:
      case SpecialPower.roastWave:
      case SpecialPower.shayariFreeze:
        SoundManager.playSfx('power_emp', volume: 0.88);
        break;
      default:
        SoundManager.playSfx('power_magnet', volume: 0.86);
    }
    if (f.isHuman || isUlt) {
      SoundManager.speak(dialogue, pitch: p.voicePitch, rate: p.voiceRate, force: isUlt);
    }

    final facingAngle = math.atan2(f.facing.y, f.facing.x);
    final dirFacing = f.facing.length2 > 0.001 ? f.facing.normalized() : Vector2(1, 0);

    _emitShockwave(f.position.x, f.position.y, radius, color, powerKind, facingAngle);
    _emitCallout('$powerName!', f.position.x, f.position.y * ArenaRenderer.perspectiveY - 40, color, isUlt ? 1.12 : 0.96);

    bool hitAnyone = false;

    switch (powerKind) {
      case SpecialPower.clutchEmp:
      case SpecialPower.shayariFreeze:
        for (final other in fighters) {
          if (!other.isActive || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= radius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
            _applyKnockback(other, dir, force * 0.88, stunSlow: isUlt ? 2.4 : 1.75);
            _emitSparks(other.position.x, other.position.y, color, 12, 1.2);
            hitAnyone = true;
          }
        }
        break;

      case SpecialPower.sniperSnap:
        f.dashTimer = 0.28;
        f.dashHitIds.clear();
        f.velocity.setFrom(dirFacing * (p.dashSpeed * 1.28));
        for (final other in fighters) {
          if (!other.isActive || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= radius + other.radius && dist > 0.5) {
            final dir = diff / dist;
            if (dir.dot(dirFacing) >= 0.45) {
              _applyKnockback(other, dirFacing, force, stunSlow: 2.0);
              _emitSparks(other.position.x, other.position.y, color, 16, 1.35);
              hitAnyone = true;
            }
          }
        }
        break;

      case SpecialPower.bassDrop:
      case SpecialPower.dripNova:
      case SpecialPower.divaFlash:
        for (final other in fighters) {
          if (!other.isActive || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= radius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
            final falloff = (1.0 - (dist / (radius + other.radius)) * 0.32).clamp(0.65, 1.0);
            _applyKnockback(other, dir, force * falloff);
            _emitSparks(other.position.x, other.position.y, color, isUlt ? 18 : 14, isUlt ? 1.45 : 1.25);
            hitAnyone = true;
          }
        }
        break;

      case SpecialPower.cipherRush:
      case SpecialPower.puneStorm:
      case SpecialPower.turboBounce:
      case SpecialPower.rocketBarrage:
        f.armorTimer = isUlt ? 1.25 : 0.85;
        f.dashTimer = 0.30;
        f.dashHitIds.clear();
        f.velocity.setFrom(dirFacing * (p.dashSpeed * (isUlt ? 1.22 : 1.12)));
        if (powerKind == SpecialPower.rocketBarrage) {
          f.shoveTimer = 0; // Reset shove immediately!
        }
        for (final other in fighters) {
          if (!other.isActive || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= radius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : dirFacing;
            _applyKnockback(other, dir, force * 0.92);
            _emitSparks(other.position.x, other.position.y, color, 12, 1.25);
            hitAnyone = true;
          }
        }
        break;

      case SpecialPower.magnetCharm:
      case SpecialPower.trophyFlare:
        for (final other in fighters) {
          if (!other.isActive || other.team == f.team) continue;
          final diff = f.position - other.position;
          final dist = diff.length;
          if (dist <= radius + other.radius) {
            final dirToSelf = dist > 0.001 ? diff / dist : Vector2(1, 0);
            _applyKnockback(other, dirToSelf, isUlt ? 310 : 265);
            hitAnyone = true;
          }
        }
        _magnetPulses.add(
          _PendingMagnetPulse(
            owner: f,
            x: f.position.x,
            y: f.position.y,
            radius: radius * 0.95,
            force: force,
          ),
        );
        break;

      case SpecialPower.roastWave:
        for (final other in fighters) {
          if (!other.isActive || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= radius + other.radius && dist > 0.5) {
            final dir = diff / dist;
            if (dir.dot(dirFacing) >= 0.42) {
              _applyKnockback(other, dir, force, stunSlow: 1.4);
              _emitCallout('ROASTED!', other.position.x, other.position.y * ArenaRenderer.perspectiveY - 26, color, 0.9);
              _emitSparks(other.position.x, other.position.y, color, 10, 1.1);
              hitAnyone = true;
            }
          }
        }
        break;

      case SpecialPower.systummSlam:
      case SpecialPower.ironBhai:
        f.armorTimer = isUlt ? 2.1 : 1.45;
        if (isUlt) {
          f.dashTimer = 0.30;
          f.velocity.setFrom(dirFacing * (p.dashSpeed * 1.15));
        }
        for (final other in fighters) {
          if (!other.isActive || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= radius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
            _applyKnockback(other, dir, force);
            _emitSparks(other.position.x, other.position.y, color, 16, 1.35);
            hitAnyone = true;
          }
        }
        break;

      case SpecialPower.starlightSpin:
        f.spinAuraTimer = 1.45;
        for (final other in fighters) {
          if (!other.isActive || other.team == f.team) continue;
          final diff = other.position - f.position;
          final dist = diff.length;
          if (dist <= radius + other.radius) {
            final dir = dist > 0.001 ? diff / dist : Vector2(1, 0);
            final tangent = Vector2(-dir.y, dir.x);
            final fling = (dir * 0.72 + tangent * 0.68).normalized();
            _applyKnockback(other, fling, force);
            _emitSparks(other.position.x, other.position.y, color, 12, 1.2);
            hitAnyone = true;
          }
        }
        break;
    }

    if (hitAnyone) {
      _hitstopTimer = isUlt ? 0.062 : 0.048;
      _triggerShake(isUlt ? 0.32 : 0.24, isUlt ? 12.5 : 9.5);
      if (hapticsNotifier.value) HapticFeedback.mediumImpact();
    } else {
      _triggerShake(0.14, 4.5);
      if (f.isHuman && hapticsNotifier.value) HapticFeedback.lightImpact();
    }
  }

  void _applyKnockback(FighterEntity target, Vector2 dir, double rawForce, {double stunSlow = 0}) {
    if (target.isArmored) {
      target.hitFlashTimer = 0.09;
      _emitCallout('BLOCKED!', target.position.x, target.position.y * ArenaRenderer.perspectiveY - 26, const Color(0xFFFFD84D), 0.85);
      return;
    }
    final impulse = rawForce / target.profile.mass;
    target.velocity.add(dir * impulse);
    target.knockbackTimer = 0.56;
    target.hitFlashTimer = 0.16;
    target.squash(0.80, 1.24);
    target.hop(120);
    if (stunSlow > 0) target.slowTimer = math.max(target.slowTimer, stunSlow);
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
    _particles.spawnCollisionSparks(x, y * ArenaRenderer.perspectiveY, color, count: count, power: power);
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
      SoundManager.playSfx('power_bass', volume: 0.72);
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
        ((msg['y'] as num?) ?? 0).toDouble() * ArenaRenderer.perspectiveY,
        Color((msg['c'] as int?) ?? 0xFFFFD84D),
        count: (msg['n'] as int?) ?? 10,
        power: ((msg['pw'] as num?) ?? 1.0).toDouble(),
      );
      SoundManager.playSfx('hit', volume: 0.65);
    } else if (kind == 'ko') {
      _particles.spawnRingOutBurst(
        ((msg['x'] as num?) ?? 0).toDouble(),
        ((msg['y'] as num?) ?? 0).toDouble() * ArenaRenderer.perspectiveY,
        Color((msg['c'] as int?) ?? 0xFFFF4263),
      );
      SoundManager.playSfx('ko_evict', volume: 0.9);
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
      'ul': stats.ultimatesUsed,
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
        double.parse(f.ultTimer.toStringAsFixed(2)),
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
    if (nextPhase != _phase) _setPhase(nextPhase);
    stats.blueScore = (msg['b'] as int?) ?? stats.blueScore;
    stats.redScore = (msg['r'] as int?) ?? stats.redScore;
    stats.roundNumber = (msg['rn'] as int?) ?? stats.roundNumber;
    stats.shovesLanded = (msg['sh'] as int?) ?? stats.shovesLanded;
    stats.powersUsed = (msg['pw'] as int?) ?? stats.powersUsed;
    stats.ultimatesUsed = (msg['ul'] as int?) ?? stats.ultimatesUsed;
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
        if (row is List && row.length >= 14) {
          final f = fighters[i];
          f.position.setValues((row[0] as num).toDouble(), (row[1] as num).toDouble());
          f.facing.setValues((row[2] as num).toDouble(), (row[3] as num).toDouble());
          f.state = FighterState.values[(row[4] as int).clamp(0, 1)];
          f.shoveTimer = (row[5] as num).toDouble();
          f.powerTimer = (row[6] as num).toDouble();
          f.ultTimer = (row[7] as num).toDouble();
          f.dashTimer = (row[8] as int) == 1 ? 0.1 : 0;
          f.armorTimer = (row[9] as int) == 1 ? 0.1 : 0;
          f.slowTimer = (row[10] as int) == 1 ? 0.1 : 0;
          f.spinAuraTimer = (row[11] as int) == 1 ? 0.1 : 0;
          f.eliminationAge = (row[12] as num).toDouble();
          f.spinAngle = (row[13] as num).toDouble();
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
        _handleLocalAction(action: 0);
      } else if (event.logicalKey == LogicalKeyboardKey.keyE) {
        _handleLocalAction(action: 1);
      } else if (event.logicalKey == LogicalKeyboardKey.keyQ) {
        _handleLocalAction(action: 2);
      } else if (isSplit2P && event.logicalKey == LogicalKeyboardKey.enter) {
        _triggerHumanAction(1, action: 0);
      } else if (isSplit2P && event.logicalKey == LogicalKeyboardKey.shiftRight) {
        _triggerHumanAction(1, action: 1);
      } else if (isSplit2P && event.logicalKey == LogicalKeyboardKey.slash) {
        _triggerHumanAction(1, action: 2);
      }
    }
    return KeyEventResult.handled;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final stepDt = dt.clamp(0.0, 0.05);
    _worldTime += stepDt;

    if (_shakeTimer > 0) _shakeTimer = math.max(0, _shakeTimer - stepDt);

    for (final f in fighters) {
      if (f.emoteTimer > 0) f.emoteTimer = math.max(0, f.emoteTimer - stepDt);
      f.updateAnimation(stepDt);
    }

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
        final tick = _phaseTimer > 1.55
            ? 3
            : (_phaseTimer > 0.90 ? 2 : (_phaseTimer > 0.28 ? 1 : 0));
        if (tick != _lastCountdownTick) {
          _lastCountdownTick = tick;
          if (tick > 0) {
            SoundManager.playSfx('countdown', volume: 0.72);
            bannerNotifier.value = '$tick';
            bannerColorNotifier.value = tick == 3
                ? const Color(0xFFFFE066)
                : (tick == 2 ? const Color(0xFFFFB732) : const Color(0xFFFF6D3F));
          } else {
            SoundManager.playSfx('task_on', volume: 0.9);
            bannerNotifier.value = 'TASK ON!';
            bannerColorNotifier.value = const Color(0xFF39FFBE);
          }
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
            _onMatchVictory(TeamSide.blue);
          } else if (stats.redScore >= config.targetKos) {
            stats.winner = TeamSide.red;
            _onMatchVictory(TeamSide.red);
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

  void _onMatchVictory(TeamSide winner) {
    SoundManager.playSfx('victory', volume: 0.95);
    final champ = fighters.firstWhere(
      (f) => f.team == winner,
      orElse: () => fighters.first,
    );
    champ.showDialogue(champ.profile.winLine);
    SoundManager.speak(
      champ.profile.winLine,
      pitch: champ.profile.voicePitch,
      rate: champ.profile.voiceRate,
      force: true,
    );
    _setPhase(MatchPhase.matchOver);
  }

  void _updateMagnetPulses(double dt) {
    for (int i = _magnetPulses.length - 1; i >= 0; i--) {
      final m = _magnetPulses[i];
      m.timer -= dt;
      if (m.timer <= 0) {
        _magnetPulses.removeAt(i);
        SoundManager.playSfx('power_bass', volume: 0.8);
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
          _particles.spawnSpinStar(f.position.x, f.position.y * ArenaRenderer.perspectiveY, f.team.glow);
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
          _particles.spawnSpinStar(f.position.x, f.position.y * ArenaRenderer.perspectiveY, f.team.glow);
        }
        continue;
      }

      if (f.shoveTimer > 0) f.shoveTimer = math.max(0, f.shoveTimer - dt);
      if (f.powerTimer > 0) f.powerTimer = math.max(0, f.powerTimer - dt);
      if (f.ultTimer > 0) f.ultTimer = math.max(0, f.ultTimer - dt);
      if (f.dashTimer > 0) f.dashTimer = math.max(0, f.dashTimer - dt);
      if (f.knockbackTimer > 0) f.knockbackTimer = math.max(0, f.knockbackTimer - dt);
      if (f.hitFlashTimer > 0) f.hitFlashTimer = math.max(0, f.hitFlashTimer - dt);
      if (f.slowTimer > 0) f.slowTimer = math.max(0, f.slowTimer - dt);
      if (f.armorTimer > 0) f.armorTimer = math.max(0, f.armorTimer - dt);
      if (f.spinAuraTimer > 0) f.spinAuraTimer = math.max(0, f.spinAuraTimer - dt);

      Vector2 moveInput;
      if (f.isHuman) {
        moveInput = (isLanHost && f.playerSlot == 1)
            ? _remoteInput
            : _combinedLocalInput(f.playerSlot ?? 0);
      } else {
        final decision = BotBrain.decide(
          bot: f,
          fighters: fighters,
          arenaRadius: arenaRadius,
          difficulty: config.difficulty,
          dt: dt,
        );
        moveInput = decision.moveDir;
        if (moveInput.length2 > 0.01) f.facing.setFrom(moveInput.normalized());
        if (decision.triggerShove) _tryShoveDash(f);
        if (decision.triggerPower) _tryPowerAbility(f, isUlt: false);
        if (decision.triggerUlt) _tryPowerAbility(f, isUlt: true);
      }

      final speedMult = f.isSlowed ? 0.50 : 1.0;

      if (moveInput.length2 > 0.015) {
        final dir = moveInput.normalized();
        f.facing.setFrom(dir);
        if (!f.isDashing) {
          final controlFactor = f.knockbackTimer > 0 ? 0.50 : 1.0;
          final accel = (f.profile.maxSpeed * speedMult * 6.4) * controlFactor;
          f.velocity.add(moveInput * (accel * dt));
        }
        if (!f.isDashing && f.velocity.length > 105 && _rng.nextDouble() < 0.22) {
          _particles.spawnDust(f.position.x, f.position.y * ArenaRenderer.perspectiveY + 14, const Color(0xFF8BE2A8));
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

      if (f.isDashing && _rng.nextDouble() < 0.85) {
        final dir = f.velocity.length2 > 1 ? f.velocity.normalized() : f.facing;
        _particles.spawnDashTrail(f.position.x, f.position.y * ArenaRenderer.perspectiveY, dir.x, dir.y, f.profile.accent);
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
              ? 1.24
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
            _emitCallout('DEFLECT!', midX, midY * ArenaRenderer.perspectiveY - 26, b.profile.accent, 0.95);
          } else {
            _applyKnockback(b, normal, a.profile.shovePower);
            a.velocity.scale(0.55);
            stats.shovesLanded++;
            _hitstopTimer = 0.042;
            _triggerShake(0.18, 7.2);
            SoundManager.playSfx('hit', volume: 0.9);
            if (hapticsNotifier.value) HapticFeedback.mediumImpact();
            _emitSparks(midX, midY, a.team.glow, 14, 1.25);
            _emitCallout('SHOVE!', midX, midY * ArenaRenderer.perspectiveY - 24, a.team.glow, 0.98);
          }
        }
        if (bShovesA) {
          b.dashHitIds.add(a.id);
          if (a.isSpinningAura) {
            _applyKnockback(b, normal, a.profile.shovePower * 1.15);
            _emitCallout('DEFLECT!', midX, midY * ArenaRenderer.perspectiveY - 26, a.profile.accent, 0.95);
          } else {
            _applyKnockback(a, -normal, b.profile.shovePower);
            b.velocity.scale(0.55);
            stats.shovesLanded++;
            _hitstopTimer = 0.042;
            _triggerShake(0.18, 7.2);
            SoundManager.playSfx('hit', volume: 0.9);
            if (hapticsNotifier.value) HapticFeedback.mediumImpact();
            _emitSparks(midX, midY, b.team.glow, 14, 1.25);
            _emitCallout('SHOVE!', midX, midY * ArenaRenderer.perspectiveY - 24, b.team.glow, 0.98);
          }
        }

        if (!aShovesB && !bShovesA && velAlongNormal < -140) {
          SoundManager.playSfx('hit', volume: 0.48);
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
        // Surviving rival shouts their KO dialogue!
        final scorer = fighters.firstWhere(
          (o) => o.isActive && o.team != f.team,
          orElse: () => f,
        );
        if (scorer.id != f.id) {
          scorer.showDialogue(scorer.profile.koLine);
          SoundManager.speak(
            scorer.profile.koLine,
            pitch: scorer.profile.voicePitch,
            rate: scorer.profile.voiceRate,
            force: true,
          );
        }
        SoundManager.playSfx('ko_evict', volume: 0.95);
        _particles.spawnRingOutBurst(f.position.x, f.position.y * ArenaRenderer.perspectiveY, f.team.primary);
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
          f.position.y.clamp(-arenaRadius * 0.85, arenaRadius * 0.85) * ArenaRenderer.perspectiveY - 18,
          const Color(0xFFFF6E6E),
          1.28,
        );
        _triggerShake(0.32, 12.0);
        _hitstopTimer = 0.058;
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
      _phaseTimer = 1.6;
      _setPhase(MatchPhase.roundOver);
    }
  }

  @override
  void render(Canvas canvas) {
    final screenSize = Size(size.x, size.y);
    _arenaRenderer.renderStudioBackdrop(
      canvas,
      screenSize,
      _worldTime,
      backdropImage: _backdropImage,
    );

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

    // Back-eliminated fighters fall BEHIND the elevated stone pedestal
    for (final f in fighters) {
      if (f.state == FighterState.eliminated && f.position.y < 0) {
        f.render(canvas, _worldTime, arenaRadius);
      }
    }

    // 2.5D extruded cylindrical pedestal wall + surface + glowing hazard ring
    _arenaRenderer.renderArenaPedestal(canvas, _worldTime);
    _arenaRenderer.renderArenaSurface(
      canvas,
      _worldTime,
      hazardIntensity: hazardIntensity,
      dangerAngles: dangerAngles,
    );

    // Shockwaves flat on arena deck
    for (final sw in _shockwaves) {
      sw.render(canvas);
    }

    // Y-sort active fighters for true 2.5D depth ordering!
    final sortedActive = fighters.where((f) => f.state == FighterState.active).toList()
      ..sort((a, b) => a.position.y.compareTo(b.position.y));
    for (final f in sortedActive) {
      f.render(canvas, _worldTime, arenaRadius);
    }

    // Front-eliminated fighters tumble down IN FRONT of the stone pedestal wall
    for (final f in fighters) {
      if (f.state == FighterState.eliminated && f.position.y >= 0) {
        f.render(canvas, _worldTime, arenaRadius);
      }
    }

    _particles.render(canvas);
    for (final c in _callouts) {
      c.render(canvas);
    }

    canvas.restore();

    super.render(canvas);
  }
}
