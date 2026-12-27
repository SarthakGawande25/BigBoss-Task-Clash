import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/fighter_profile.dart';
import '../models/game_config.dart';
import 'badge_painter.dart';
import 'lan_lobby_dialog.dart';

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
  int _editingSlot = 0; // 0 = P1, 1 = P2 (used in 2P Split mode)
  bool _showLanLobby = false;

  @override
  void initState() {
    super.initState();
    _config = widget.initialConfig;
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
    if (_config.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() {
      if (_isSplit && _editingSlot == 1) {
        _config = _config.copyWith(p2ProfileId: id);
      } else {
        _config = _config.copyWith(p1ProfileId: id);
      }
    });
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
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _HomeBackdropPainter(phase: phase)),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxHeight < 420;
                    final padH = compact ? 12.0 : 20.0;
                    final padV = compact ? 7.0 : 12.0;
                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
                      child: Column(
                        children: [
                          _buildHeader(compact, phase),
                          SizedBox(height: compact ? 7 : 11),
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  width: (constraints.maxWidth * 0.34).clamp(215.0, 315.0),
                                  child: _buildModeCard(compact),
                                ),
                                SizedBox(width: compact ? 9 : 13),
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
                          SizedBox(height: compact ? 7 : 11),
                          _buildFooter(compact, phase),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (_showLanLobby)
                Positioned.fill(
                  child: LanLobbyOverlay(
                    baseConfig: _config,
                    onClose: () => setState(() => _showLanLobby = false),
                    onConnected: (payload) {
                      setState(() => _showLanLobby = false);
                      widget.onStartLanMatch(payload);
                    },
                  ),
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
          size: Size(compact ? 54 : 70, compact ? 34 : 44),
          painter: StudioEyePainter(phase: phase),
        ),
        SizedBox(width: compact ? 8 : 12),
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
                          fontSize: compact ? 18.5 : 25,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4,
                          color: Colors.white,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF39FF9E), Color(0xFF1CC8FF)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'v2.0',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0A0318),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF385C),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '8 ALL-STARS • UNIQUE POWERS • WI-FI & SPLIT PLAY',
                    style: TextStyle(
                      fontSize: compact ? 8.8 : 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: const Color(0xFFFFD87A).withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _buildPillToggle(
          icon: Icons.wifi_tethering_rounded,
          label: 'WI-FI PLAY',
          active: true,
          accent: const Color(0xFF42F5FF),
          compact: compact,
          onTap: () => setState(() => _showLanLobby = true),
        ),
        const SizedBox(width: 6),
        _buildPillToggle(
          icon: _config.hapticsEnabled ? Icons.vibration : Icons.phonelink_erase,
          label: _config.hapticsEnabled ? 'VIBE' : 'MUTE',
          active: _config.hapticsEnabled,
          compact: compact,
          onTap: () {
            setState(() {
              _config = _config.copyWith(hapticsEnabled: !_config.hapticsEnabled);
            });
            if (_config.hapticsEnabled) HapticFeedback.selectionClick();
          },
        ),
      ],
    );
  }

  Widget _buildModeCard(bool compact) {
    return _StudioCard(
      padding: EdgeInsets.all(compact ? 9 : 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel('MATCH MODE', compact),
              SizedBox(height: compact ? 4 : 6),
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
                        if (_config.hapticsEnabled) HapticFeedback.selectionClick();
                        setState(() => _config = _config.copyWith(mode: GameMode.oneVsOne));
                      },
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _selectorChip(
                      label: '2v2',
                      sub: 'TEAM CLASH',
                      selected: _config.mode == GameMode.twoVsTwo,
                      accent: const Color(0xFFFF68D0),
                      compact: compact,
                      onTap: () {
                        if (_config.hapticsEnabled) HapticFeedback.selectionClick();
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
              _sectionLabel('HOW TO PLAY', compact),
              SizedBox(height: compact ? 4 : 6),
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
                        if (_config.hapticsEnabled) HapticFeedback.selectionClick();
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
                  const SizedBox(width: 5),
                  Expanded(
                    child: _selectorChip(
                      label: '2P SPLIT',
                      sub: '1 DEVICE',
                      selected: _isSplit,
                      accent: const Color(0xFF42F5FF),
                      compact: compact,
                      onTap: () {
                        if (_config.hapticsEnabled) HapticFeedback.selectionClick();
                        setState(() {
                          _config = _config.copyWith(
                            controlScheme: ControlScheme.splitTwoPlayer,
                            networkRole: NetworkRole.none,
                          );
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: _selectorChip(
                      label: 'WI-FI',
                      sub: '2 PHONES',
                      selected: false,
                      accent: const Color(0xFFFFD84D),
                      compact: compact,
                      onTap: () => setState(() => _showLanLobby = true),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel(_isSplit ? 'SELECT PLAYER SLOT' : 'YOUR TEAM', compact),
              SizedBox(height: compact ? 4 : 6),
              if (!_isSplit)
                Row(
                  children: [
                    Expanded(child: _teamChip(TeamSide.blue, compact)),
                    const SizedBox(width: 7),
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
                        onTap: () {
                          if (_config.hapticsEnabled) HapticFeedback.selectionClick();
                          setState(() => _editingSlot = 0);
                        },
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: _selectorChip(
                        label: 'P2 RED',
                        sub: 'RIGHT EDGE',
                        selected: _editingSlot == 1,
                        accent: TeamSide.red.primary,
                        compact: compact,
                        onTap: () {
                          if (_config.hapticsEnabled) HapticFeedback.selectionClick();
                          setState(() => _editingSlot = 1);
                        },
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
      sub: side == TeamSide.blue ? 'TEAM ALPHA' : 'TEAM FURY',
      selected: selected,
      accent: side.primary,
      compact: compact,
      onTap: () {
        if (_config.hapticsEnabled) HapticFeedback.selectionClick();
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
        : 'ALL-STAR ROSTER (8)';

    return _StudioCard(
      padding: EdgeInsets.all(compact ? 9 : 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _sectionLabel(slotLabel, compact),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: activeProfile.accent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: activeProfile.accent.withValues(alpha: 0.85)),
                    ),
                    child: Text(
                      '${activeProfile.name} • ${activeProfile.powerName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 8.5 : 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 5 : 8),
          // 4 x 2 responsive grid for all 8 real-life-inspired contestants
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                const cols = 4;
                const rows = 2;
                final cellW = c.maxWidth / cols;
                final cellH = c.maxHeight / rows;
                final badgeSize = math.min(
                  cellW - (compact ? 22 : 30),
                  cellH - (compact ? 24 : 30),
                ).clamp(28.0, 62.0);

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
                              padding: EdgeInsets.all(compact ? 2.5 : 4.0),
                              child: GestureDetector(
                                onTap: () => _selectProfile(profile.id),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: compact ? 3 : 5,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    color: selected
                                        ? profile.accent.withValues(alpha: 0.22)
                                        : Colors.white.withValues(alpha: 0.04),
                                    border: Border.all(
                                      color: selected
                                          ? profile.accent
                                          : Colors.white.withValues(alpha: 0.14),
                                      width: selected ? 2.0 : 1.0,
                                    ),
                                    boxShadow: selected
                                        ? [
                                            BoxShadow(
                                              color: profile.accent.withValues(alpha: 0.32),
                                              blurRadius: 10,
                                            ),
                                          ]
                                        : null,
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
                                            _miniCornerBadge(
                                              'P2',
                                              TeamSide.red.primary,
                                              right: -3,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        profile.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: compact ? 8.3 : 10,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.4,
                                          color: selected
                                              ? const Color(0xFFFFF0A6)
                                              : Colors.white.withValues(alpha: 0.85),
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
          SizedBox(height: compact ? 4 : 6),
          // Selected character unique power callout strip
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: compact ? 3 : 5),
            decoration: BoxDecoration(
              color: activeProfile.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: activeProfile.accent.withValues(alpha: 0.40)),
            ),
            child: Row(
              children: [
                Icon(Icons.flash_on_rounded, size: 13, color: activeProfile.accent),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    '${activeProfile.powerName}: ${activeProfile.powerDesc}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 8.6 : 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 4 : 6),
          Row(
            children: [
              Expanded(child: _statBar('SPEED', activeProfile.speedRating, const Color(0xFF39FFBE), compact)),
              const SizedBox(width: 8),
              Expanded(child: _statBar('SHOVE', activeProfile.powerRating, const Color(0xFF42F5FF), compact)),
              const SizedBox(width: 8),
              Expanded(child: _statBar('WEIGHT', activeProfile.weightRating, const Color(0xFFFF9A3C), compact)),
              const SizedBox(width: 8),
              Expanded(child: _statBar('POWER', activeProfile.specialRating, activeProfile.accent, compact)),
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
          style: const TextStyle(
            fontSize: 7.0,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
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
            fontSize: compact ? 7.8 : 9.0,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.6,
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: List.generate(5, (i) {
            final filled = i < rating;
            return Expanded(
              child: Container(
                height: compact ? 4.5 : 6.0,
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(
                  color: filled ? color : Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildFooter(bool compact, double phase) {
    final pulse = 1.0 + 0.025 * math.sin(phase * 2.5);
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: compact ? 7 : 10,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF140729).withValues(alpha: 0.76),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFFFC13B).withValues(alpha: 0.30),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.emoji_events, color: Color(0xFFFFD047), size: 16),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    _isSplit
                        ? 'FIRST TO 3 KOs • P1 LEFT • P2 RIGHT • TAP EMOTE TO TAUNT!'
                        : 'FIRST TO 3 KOs • MOVE, SHOVE, UNLEASH UNIQUE POWER & EMOTES!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 9.0 : 10.6,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(width: compact ? 10 : 14),
        Transform.scale(
          scale: pulse,
          child: GestureDetector(
            onTap: () {
              if (_config.hapticsEnabled) HapticFeedback.mediumImpact();
              widget.onStartMatch(_config);
            },
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 24 : 36,
                vertical: compact ? 10 : 13,
              ),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFE169), Color(0xFFFF9B1C), Color(0xFFFF385C)],
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white.withValues(alpha: 0.75), width: 2.0),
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
                      fontSize: compact ? 14.5 : 17,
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
        fontSize: compact ? 8.8 : 10.2,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.2,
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
        padding: EdgeInsets.symmetric(
          horizontal: 5,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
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
            width: selected ? 2.0 : 1.0,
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
                fontSize: compact ? 10.5 : 12.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
                color: selected ? Colors.white : Colors.white.withValues(alpha: 0.72),
              ),
            ),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 7.0 : 8.2,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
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
          horizontal: compact ? 9 : 11,
          vertical: compact ? 5 : 7,
        ),
        decoration: BoxDecoration(
          color: active ? c.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? c.withValues(alpha: 0.80) : Colors.white.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 13.5 : 15.5, color: active ? c : Colors.white54),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: compact ? 8.8 : 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                color: active ? Colors.white : Colors.white54,
              ),
            ),
          ],
        ),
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
        color: const Color(0xFF15082A).withValues(alpha: 0.80),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFFFC13B).withValues(alpha: 0.34),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _HomeBackdropPainter extends CustomPainter {
  final double phase;
  const _HomeBackdropPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.25),
          radius: 1.05,
          colors: [
            Color(0xFF34125E),
            Color(0xFF170730),
            Color(0xFF090214),
          ],
        ).createShader(rect),
    );

    _beam(
      canvas,
      Offset(size.width * 0.12, -16),
      math.pi * 0.34 + math.sin(phase) * 0.16,
      size.height * 1.4,
      const Color(0xFF28D6FF).withValues(alpha: 0.09),
    );
    _beam(
      canvas,
      Offset(size.width * 0.88, -16),
      math.pi * 0.66 + math.cos(phase) * 0.16,
      size.height * 1.4,
      const Color(0xFFFF427D).withValues(alpha: 0.09),
    );
    _beam(
      canvas,
      Offset(size.width * 0.50, -24),
      math.pi * 0.50 + math.sin(phase * 0.7) * 0.22,
      size.height * 1.3,
      const Color(0xFFFFCA42).withValues(alpha: 0.07),
    );

    final c = Offset(size.width * 0.5, size.height * 1.06);
    final ringPaint = Paint()
      ..color = const Color(0xFFFFC13B).withValues(alpha: 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(c, size.height * 0.22 * i, ringPaint);
    }

    final rng = math.Random(17);
    for (int i = 0; i < 28; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final tw = 0.4 + 0.6 * math.sin(phase * 2 + i * 0.9);
      canvas.drawCircle(
        Offset(x, y),
        1.4 + tw * 1.2,
        Paint()..color = const Color(0xFFFFE58A).withValues(alpha: 0.18 * tw),
      );
    }
  }

  void _beam(Canvas canvas, Offset origin, double angle, double len, Color color) {
    final p1 = Offset(
      origin.dx + math.cos(angle - 0.15) * len,
      origin.dy + math.sin(angle - 0.15) * len,
    );
    final p2 = Offset(
      origin.dx + math.cos(angle + 0.15) * len,
      origin.dy + math.sin(angle + 0.15) * len,
    );
    final path = Path()
      ..moveTo(origin.dx, origin.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: origin, radius: len)),
    );
  }

  @override
  bool shouldRepaint(covariant _HomeBackdropPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
