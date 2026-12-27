import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../audio/sound_manager.dart';
import '../models/fighter_profile.dart';
import '../models/game_config.dart';
import 'badge_painter.dart';
import 'lan_lobby_dialog.dart';
import 'manual_overlay.dart';

class HomeScreen extends StatefulWidget {
  final MatchConfig initialConfig;
  final ValueChanged<MatchConfig> onStartMatch;
  final ValueChanged<LanLaunchPayload> onStartLanMatch;

  const HomeScreen({
    super.key,
    required this.initialConfig,
    required this.onStartMatch,
    required this.onStartLanMatch,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late MatchConfig _config;
  late AnimationController _anim;
  int _editingSlot = 0;
  bool _showLanLobby = false;
  bool _showManual = false;

  @override
  void initState() {
    super.initState();
    _config = widget.initialConfig;
    SoundManager.sfxEnabled = _config.sfxEnabled;
    SoundManager.voiceEnabled = _config.voiceEnabled;
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  bool get _isSplit => _config.controlScheme == ControlScheme.splitTwoPlayer;

  void _selectProfile(String id) {
    SoundManager.playSfx('tap');
    if (_config.hapticsEnabled) HapticFeedback.selectionClick();
    final p = FighterProfile.byId(id);
    setState(() {
      if (_isSplit && _editingSlot == 1) {
        _config = _config.copyWith(p2ProfileId: id);
      } else {
        _config = _config.copyWith(p1ProfileId: id);
      }
    });
    SoundManager.speak(p.introLine, pitch: p.voicePitch, rate: p.voiceRate, force: true);
  }

  @override
  Widget build(BuildContext context) {
    final activeProfileId =
        (_isSplit && _editingSlot == 1) ? _config.p2ProfileId : _config.p1ProfileId;
    final activeProfile = FighterProfile.byId(activeProfileId);
    final activeTeam =
        (_isSplit && _editingSlot == 1) ? TeamSide.red : (_isSplit ? TeamSide.blue : _config.p1Team);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0318),
      body: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) {
          final phase = _anim.value * math.pi * 2;
          return Stack(
            fit: StackFit.expand,
            children: [
              // Photorealistic 3D grand-finale studio stage image
              Image.asset(
                'assets/images/home_studio_bg.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.expand(),
              ),
              // Subtle atmospheric vignette so UI cards remain razor-sharp
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.1),
                    radius: 1.0,
                    colors: [
                      Color(0x55120528),
                      Color(0xB80A0318),
                    ],
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxHeight < 420;
                    final padH = compact ? 10.0 : 18.0;
                    final padV = compact ? 6.0 : 11.0;
                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
                      child: Column(
                        children: [
                          _buildHeader(compact, phase),
                          SizedBox(height: compact ? 6 : 10),
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  width: (constraints.maxWidth * 0.33).clamp(210.0, 315.0),
                                  child: _buildModeCard(compact),
                                ),
                                SizedBox(width: compact ? 8 : 12),
                                Expanded(
                                  child: _buildContestantCard(
                                    compact: compact,
                                    activeProfile: activeProfile,
                                    activeTeam: activeTeam,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: compact ? 6 : 10),
                          _buildFooter(compact, phase, activeProfile),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (_showLanLobby)
                LanLobbyOverlay(
                  baseConfig: _config,
                  onClose: () => setState(() => _showLanLobby = false),
                  onConnected: (payload) {
                    setState(() => _showLanLobby = false);
                    widget.onStartLanMatch(payload);
                  },
                ),
              if (_showManual)
                ManualOverlay(
                  onClose: () => setState(() => _showManual = false),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(bool compact, double phase) {
    return Row(
      children: [
        CustomPaint(
          size: Size(compact ? 50 : 66, compact ? 32 : 42),
          painter: StudioEyePainter(phase: phase),
        ),
        SizedBox(width: compact ? 7 : 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [
                          Color(0xFFFFF3B0),
                          Color(0xFFFFC13B),
                          Color(0xFFFF7A2F),
                          Color(0xFFFFE57F),
                        ],
                      ).createShader(bounds),
                      child: Text(
                        'BIGG BOSS: TASK CLASH',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 17.5 : 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.3,
                          color: Colors.white,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFD84D), Color(0xFFFF6D3F)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'v3.0',
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0A0318),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '2.5D GARDEN ARENA • DUAL POWERS • VOICES • WI-FI',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 8.2 : 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: const Color(0xFFFFD87A).withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        _buildPillToggle(
          icon: Icons.menu_book_rounded,
          label: 'MANUAL',
          active: true,
          accent: const Color(0xFFFFD84D),
          compact: compact,
          onTap: () {
            SoundManager.playSfx('tap');
            setState(() => _showManual = true);
          },
        ),
        const SizedBox(width: 5),
        _buildPillToggle(
          icon: Icons.wifi_tethering_rounded,
          label: 'WI-FI',
          active: true,
          accent: const Color(0xFF42F5FF),
          compact: compact,
          onTap: () {
            SoundManager.playSfx('tap');
            setState(() => _showLanLobby = true);
          },
        ),
        const SizedBox(width: 5),
        _buildIconPill(
          icon: _config.sfxEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
          active: _config.sfxEnabled,
          compact: compact,
          onTap: () {
            setState(() => _config = _config.copyWith(sfxEnabled: !_config.sfxEnabled));
            SoundManager.sfxEnabled = _config.sfxEnabled;
            SoundManager.playSfx('tap');
          },
        ),
        const SizedBox(width: 5),
        _buildIconPill(
          icon: _config.voiceEnabled ? Icons.record_voice_over_rounded : Icons.voice_over_off_rounded,
          active: _config.voiceEnabled,
          accent: const Color(0xFFFF68D0),
          compact: compact,
          onTap: () {
            setState(() => _config = _config.copyWith(voiceEnabled: !_config.voiceEnabled));
            SoundManager.voiceEnabled = _config.voiceEnabled;
            if (!_config.voiceEnabled) SoundManager.stopVoice();
          },
        ),
      ],
    );
  }

  Widget _buildModeCard(bool compact) {
    return _StudioCard(
      padding: EdgeInsets.all(compact ? 8 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel('MATCH MODE', compact),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: _selectorChip(
                      label: '1v1',
                      sub: 'DUEL',
                      selected: _config.mode == GameMode.oneVsOne,
                      accent: const Color(0xFFFFC13B),
                      compact: compact,
                      onTap: () {
                        SoundManager.playSfx('tap');
                        setState(() => _config = _config.copyWith(mode: GameMode.oneVsOne));
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _selectorChip(
                      label: '2v2',
                      sub: 'TEAM',
                      selected: _config.mode == GameMode.twoVsTwo,
                      accent: const Color(0xFFFF68D0),
                      compact: compact,
                      onTap: () {
                        SoundManager.playSfx('tap');
                        setState(() => _config = _config.copyWith(mode: GameMode.twoVsTwo));
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel('AI DIFFICULTY', compact),
              const SizedBox(height: 4),
              Row(
                children: DifficultyLevel.values.map((d) {
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: d != DifficultyLevel.legendary ? 4 : 0),
                      child: _selectorChip(
                        label: d.label,
                        sub: d.sub,
                        selected: _config.difficulty == d,
                        accent: d.color,
                        compact: compact,
                        onTap: () {
                          SoundManager.playSfx('tap');
                          setState(() => _config = _config.copyWith(difficulty: d));
                        },
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel('CONTROLS', compact),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: _selectorChip(
                      label: '1P AI',
                      sub: 'SOLO',
                      selected: !_isSplit,
                      accent: const Color(0xFF39FFBE),
                      compact: compact,
                      onTap: () {
                        SoundManager.playSfx('tap');
                        setState(() {
                          _editingSlot = 0;
                          _config = _config.copyWith(
                            controlScheme: ControlScheme.soloVsAi,
                            networkRole: NetworkRole.none,
                          );
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _selectorChip(
                      label: '2P SPLIT',
                      sub: '1 DEVICE',
                      selected: _isSplit,
                      accent: const Color(0xFF42F5FF),
                      compact: compact,
                      onTap: () {
                        SoundManager.playSfx('tap');
                        setState(() {
                          _config = _config.copyWith(
                            controlScheme: ControlScheme.splitTwoPlayer,
                            networkRole: NetworkRole.none,
                          );
                        });
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel(_isSplit ? 'PLAYER SLOT' : 'YOUR TEAM', compact),
              const SizedBox(height: 4),
              if (!_isSplit)
                Row(
                  children: [
                    Expanded(child: _teamChip(TeamSide.blue, compact)),
                    const SizedBox(width: 6),
                    Expanded(child: _teamChip(TeamSide.red, compact)),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _selectorChip(
                        label: 'P1 BLUE',
                        sub: 'LEFT EDGE',
                        selected: _editingSlot == 0,
                        accent: TeamSide.blue.primary,
                        compact: compact,
                        onTap: () => setState(() => _editingSlot = 0),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _selectorChip(
                        label: 'P2 RED',
                        sub: 'RIGHT EDGE',
                        selected: _editingSlot == 1,
                        accent: TeamSide.red.primary,
                        compact: compact,
                        onTap: () => setState(() => _editingSlot = 1),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _teamChip(TeamSide side, bool compact) {
    final selected = _config.p1Team == side;
    return _selectorChip(
      label: side.label,
      sub: side == TeamSide.blue ? 'ALPHA' : 'FURY',
      selected: selected,
      accent: side.primary,
      compact: compact,
      onTap: () {
        SoundManager.playSfx('tap');
        setState(() => _config = _config.copyWith(p1Team: side));
      },
    );
  }

  Widget _buildContestantCard({
    required bool compact,
    required FighterProfile activeProfile,
    required TeamSide activeTeam,
  }) {
    final slotLabel = _isSplit
        ? (_editingSlot == 0 ? 'P1 (BLUE) FIGHTER' : 'P2 (RED) FIGHTER')
        : 'ALL-STARS (8)';

    return _StudioCard(
      padding: EdgeInsets.all(compact ? 8 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _sectionLabel(slotLabel, compact),
              const SizedBox(width: 6),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: activeProfile.accent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: activeProfile.accent.withValues(alpha: 0.85)),
                    ),
                    child: Text(
                      '${activeProfile.name} • ${activeProfile.seasonBadge}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 8.2 : 9.6,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 4 : 7),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                const cols = 4;
                const rows = 2;
                final cellW = c.maxWidth / cols;
                final cellH = c.maxHeight / rows;
                final badgeSize = math.min(
                  cellW - (compact ? 22 : 30),
                  cellH - (compact ? 22 : 28),
                ).clamp(26.0, 60.0);

                return Column(
                  children: List.generate(rows, (r) {
                    return Expanded(
                      child: Row(
                        children: List.generate(cols, (col) {
                          final profile = FighterProfile.roster[r * cols + col];
                          final isP1 = _config.p1ProfileId == profile.id;
                          final isP2 = _isSplit && _config.p2ProfileId == profile.id;
                          final selected = _isSplit
                              ? (_editingSlot == 0 ? isP1 : isP2)
                              : isP1;
                          final badgeTeam = isP2 && !(_editingSlot == 0 && isP1)
                              ? TeamSide.red
                              : (isP1 && _isSplit ? TeamSide.blue : activeTeam);

                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.all(compact ? 2.0 : 3.5),
                              child: GestureDetector(
                                onTap: () => _selectProfile(profile.id),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 3,
                                    vertical: compact ? 2 : 4,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(11),
                                    color: selected
                                        ? profile.accent.withValues(alpha: 0.24)
                                        : Colors.white.withValues(alpha: 0.045),
                                    border: Border.all(
                                      color: selected
                                          ? profile.accent
                                          : Colors.white.withValues(alpha: 0.14),
                                      width: selected ? 2.0 : 1.0,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          CustomPaint(
                                            size: Size.square(badgeSize),
                                            painter: FighterBadgePainter(
                                              profile: profile,
                                              team: selected ? badgeTeam : activeTeam,
                                            ),
                                          ),
                                          if (isP1)
                                            _miniCornerBadge(
                                              _isSplit ? 'P1' : 'YOU',
                                              _isSplit ? TeamSide.blue.primary : activeTeam.primary,
                                              left: -3,
                                            ),
                                          if (isP2)
                                            _miniCornerBadge('P2', TeamSide.red.primary, right: -3),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        profile.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: compact ? 8.0 : 9.6,
                                          fontWeight: FontWeight.w900,
                                          color: selected
                                              ? const Color(0xFFFFF0A6)
                                              : Colors.white.withValues(alpha: 0.88),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    );
                  }),
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          // Dual power + dialogue strip
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: compact ? 3 : 4.5),
            decoration: BoxDecoration(
              color: activeProfile.accent.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: activeProfile.accent.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Icon(Icons.flash_on_rounded, size: 12.5, color: activeProfile.accent),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'PWR: ${activeProfile.powerName}  •  ULT: ${activeProfile.ultName}  •  "${activeProfile.introLine}"',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 8.1 : 9.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white.withValues(alpha: 0.94),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: _statBar('SPEED', activeProfile.speedRating, const Color(0xFF39FFBE), compact)),
              const SizedBox(width: 8),
              Expanded(child: _statBar('SHOVE', activeProfile.powerRating, const Color(0xFF42F5FF), compact)),
              const SizedBox(width: 8),
              Expanded(child: _statBar('WEIGHT', activeProfile.weightRating, const Color(0xFFFF9A3C), compact)),
              const SizedBox(width: 8),
              Expanded(child: _statBar('POWERS', activeProfile.specialRating, activeProfile.accent, compact)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniCornerBadge(String text, Color color, {double? left, double? right}) {
    return Positioned(
      top: -4,
      left: left,
      right: right,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF0A0419), width: 1.1),
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 6.8, fontWeight: FontWeight.w900, color: Colors.white),
        ),
      ),
    );
  }

  Widget _statBar(String label, int rating, Color color, bool compact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: compact ? 7.5 : 8.6,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.6,
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: List.generate(5, (i) {
            return Expanded(
              child: Container(
                height: compact ? 4.2 : 5.5,
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(
                  color: i < rating ? color : Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildFooter(bool compact, double phase, FighterProfile activeProfile) {
    final pulse = 1.0 + 0.025 * math.sin(phase * 2.5);
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => SoundManager.speak(
              activeProfile.introLine,
              pitch: activeProfile.voicePitch,
              rate: activeProfile.voiceRate,
              force: true,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 14,
                vertical: compact ? 6 : 9,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF140729).withValues(alpha: 0.80),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFFC13B).withValues(alpha: 0.34),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.record_voice_over_rounded, color: Color(0xFFFFD047), size: 15),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      'PASSIVE: ${activeProfile.passiveTrait}  •  Tap to hear "${activeProfile.introLine}"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 8.8 : 10.2,
                        fontWeight: FontWeight.w800,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(width: compact ? 10 : 14),
        Transform.scale(
          scale: pulse,
          child: GestureDetector(
            onTap: () {
              SoundManager.playSfx('task_on', volume: 0.85);
              if (_config.hapticsEnabled) HapticFeedback.mediumImpact();
              widget.onStartMatch(_config);
            },
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 22 : 34,
                vertical: compact ? 9 : 12,
              ),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFE169), Color(0xFFFF9B1C), Color(0xFFFF385C)],
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white.withValues(alpha: 0.78), width: 2.0),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF9B1C).withValues(alpha: 0.55),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.play_arrow_rounded, color: Color(0xFF1A0726), size: 22),
                  const SizedBox(width: 4),
                  Text(
                    'START TASK',
                    style: TextStyle(
                      fontSize: compact ? 14 : 16.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                      color: const Color(0xFF1A0726),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(String text, bool compact) {
    return Text(
      text,
      style: TextStyle(
        fontSize: compact ? 8.3 : 9.8,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.1,
        color: const Color(0xFFFFD87A),
      ),
    );
  }

  Widget _selectorChip({
    required String label,
    required String sub,
    required bool selected,
    required Color accent,
    required bool compact,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: EdgeInsets.symmetric(horizontal: 4, vertical: compact ? 4.5 : 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    accent.withValues(alpha: 0.36),
                    accent.withValues(alpha: 0.14),
                  ],
                )
              : null,
          color: selected ? null : Colors.white.withValues(alpha: 0.05),
          border: Border.all(
            color: selected ? accent : Colors.white.withValues(alpha: 0.16),
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 9.8 : 11.8,
                fontWeight: FontWeight.w900,
                color: selected ? Colors.white : Colors.white.withValues(alpha: 0.72),
              ),
            ),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 6.5 : 7.8,
                fontWeight: FontWeight.w700,
                color: selected ? accent : Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPillToggle({
    required IconData icon,
    required String label,
    required bool active,
    required bool compact,
    required VoidCallback onTap,
    Color? accent,
  }) {
    final c = accent ?? const Color(0xFFFFC13B);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 5 : 6.5,
        ),
        decoration: BoxDecoration(
          color: active ? c.withValues(alpha: 0.20) : Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? c.withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 13 : 15, color: active ? c : Colors.white54),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: compact ? 8.3 : 9.6,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
                color: active ? Colors.white : Colors.white54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconPill({
    required IconData icon,
    required bool active,
    required bool compact,
    required VoidCallback onTap,
    Color? accent,
  }) {
    final c = accent ?? const Color(0xFFFFC13B);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: compact ? 28 : 34,
        height: compact ? 28 : 34,
        decoration: BoxDecoration(
          color: active ? c.withValues(alpha: 0.20) : Colors.white.withValues(alpha: 0.07),
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? c.withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.2),
          ),
        ),
        child: Icon(icon, size: compact ? 14 : 17, color: active ? c : Colors.white54),
      ),
    );
  }
}

class _StudioCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const _StudioCard({required this.child, required this.padding});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFF130627).withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFFFC13B).withValues(alpha: 0.42),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.50),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}
