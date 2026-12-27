import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/fighter_profile.dart';
import '../models/game_config.dart';
import 'badge_painter.dart';

class HomeScreen extends StatefulWidget {
  final MatchConfig initialConfig;
  final ValueChanged<MatchConfig> onStartMatch;

  const HomeScreen({
    super.key,
    required this.initialConfig,
    required this.onStartMatch,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late MatchConfig _config;
  late AnimationController _anim;
  int _editingSlot = 0; // 0 = P1, 1 = P2 (used in 2P Split mode)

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
              // Animated reality-TV studio backdrop
              Positioned.fill(
                child: CustomPaint(painter: _HomeBackdropPainter(phase: phase)),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxHeight < 420;
                    final padH = compact ? 14.0 : 22.0;
                    final padV = compact ? 8.0 : 14.0;
                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
                      child: Column(
                        children: [
                          _buildHeader(compact, phase),
                          SizedBox(height: compact ? 8 : 12),
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  width: (constraints.maxWidth * 0.34).clamp(210.0, 315.0),
                                  child: _buildModeCard(compact),
                                ),
                                SizedBox(width: compact ? 10 : 14),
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
                          SizedBox(height: compact ? 8 : 12),
                          _buildFooter(compact, phase),
                        ],
                      ),
                    );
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
          size: Size(compact ? 58 : 74, compact ? 36 : 46),
          painter: StudioEyePainter(phase: phase),
        ),
        SizedBox(width: compact ? 8 : 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ShaderMask(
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
                style: TextStyle(
                  fontSize: compact ? 20 : 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                  color: Colors.white,
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF385C),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'GARDEN AREA • RING-OUT SHOWDOWN',
                  style: TextStyle(
                    fontSize: compact ? 9.5 : 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.8,
                    color: const Color(0xFFFFD87A).withValues(alpha: 0.86),
                  ),
                ),
              ],
            ),
          ],
        ),
        const Spacer(),
        _buildPillToggle(
          icon: _config.hapticsEnabled ? Icons.vibration : Icons.phonelink_erase,
          label: _config.hapticsEnabled ? 'HAPTICS ON' : 'HAPTICS OFF',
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
      padding: EdgeInsets.all(compact ? 10 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionLabel('MATCH MODE', compact),
              SizedBox(height: compact ? 5 : 7),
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
                  const SizedBox(width: 8),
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
              _sectionLabel('CONTROLS', compact),
              SizedBox(height: compact ? 5 : 7),
              Row(
                children: [
                  Expanded(
                    child: _selectorChip(
                      label: '1P vs AI',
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
                          );
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _selectorChip(
                      label: '2P SPLIT',
                      sub: 'SAME DEVICE',
                      selected: _isSplit,
                      accent: const Color(0xFF42F5FF),
                      compact: compact,
                      onTap: () {
                        if (_config.hapticsEnabled) HapticFeedback.selectionClick();
                        setState(() {
                          _config = _config.copyWith(
                            controlScheme: ControlScheme.splitTwoPlayer,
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
              _sectionLabel(_isSplit ? 'SELECT PLAYER SLOT' : 'YOUR TEAM', compact),
              SizedBox(height: compact ? 5 : 7),
              if (!_isSplit)
                Row(
                  children: [
                    Expanded(
                      child: _teamChip(TeamSide.blue, compact),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _teamChip(TeamSide.red, compact),
                    ),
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
                    const SizedBox(width: 8),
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
        ? (_editingSlot == 0 ? 'P1 (BLUE) CONTESTANT' : 'P2 (RED) CONTESTANT')
        : 'PICK YOUR CONTESTANT';

    return _StudioCard(
      padding: EdgeInsets.all(compact ? 10 : 14),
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
                      color: activeTeam.primary.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: activeTeam.primary.withValues(alpha: 0.7)),
                    ),
                    child: Text(
                      '${activeProfile.name} • ${activeProfile.role.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 8.5 : 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 7 : 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final badgePad = compact ? 4.0 : 6.0;
                final perSlotW = c.maxWidth / 6.0;
                final badgeSize = math.min(
                  perSlotW - badgePad * 2 - 12.0,
                  c.maxHeight - (compact ? 28 : 34),
                ).clamp(36.0, 82.0);
                return Row(
                  children: FighterProfile.roster.map((profile) {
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
                        padding: EdgeInsets.symmetric(horizontal: compact ? 2.5 : 4.0),
                        child: GestureDetector(
                          onTap: () => _selectProfile(profile.id),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: EdgeInsets.all(badgePad),
                            decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: selected
                              ? badgeTeam.primary.withValues(alpha: 0.22)
                              : Colors.white.withValues(alpha: 0.04),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFFFFD86A)
                                : Colors.white.withValues(alpha: 0.14),
                            width: selected ? 2.2 : 1.0,
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: badgeTeam.primary.withValues(alpha: 0.35),
                                    blurRadius: 12,
                                  ),
                                ]
                              : null,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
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
                                    left: -2,
                                  ),
                                if (isP2)
                                  _miniCornerBadge(
                                    'P2',
                                    TeamSide.red.primary,
                                    right: -2,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profile.shortTag,
                              style: TextStyle(
                                fontSize: compact ? 9.5 : 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                                color: selected
                                    ? const Color(0xFFFFE57F)
                                    : Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
                );
              },
            ),
          ),
          SizedBox(height: compact ? 6 : 10),
          // Crisp compact stat bars for selected contestant
          Row(
            children: [
              Expanded(child: _statBar('SPEED', activeProfile.speedRating, const Color(0xFF39FFBE), compact)),
              const SizedBox(width: 10),
              Expanded(child: _statBar('SHOVE', activeProfile.powerRating, const Color(0xFF42F5FF), compact)),
              const SizedBox(width: 10),
              Expanded(child: _statBar('WEIGHT', activeProfile.weightRating, const Color(0xFFFF9A3C), compact)),
              const SizedBox(width: 10),
              Expanded(child: _statBar('MIC BLAST', activeProfile.micRating, const Color(0xFFFF68D0), compact)),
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
        padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF0A0419), width: 1.2),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 7.5,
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
            fontSize: compact ? 8 : 9.2,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.7,
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 3),
        Row(
          children: List.generate(5, (i) {
            final filled = i < rating;
            return Expanded(
              child: Container(
                height: compact ? 5 : 6.5,
                margin: const EdgeInsets.only(right: 2.5),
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
                        ? 'FIRST TO 3 KOs • P1 LEFT EDGE • P2 RIGHT EDGE • KNOCK RIVALS OFF THE GLOWING RING!'
                        : 'FIRST TO 3 KOs • LEFT THUMB: MOVE • RIGHT THUMB: SHOVE & MIC DROP!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 9.2 : 10.8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(width: compact ? 12 : 16),
        Transform.scale(
          scale: pulse,
          child: GestureDetector(
            onTap: () {
              if (_config.hapticsEnabled) HapticFeedback.mediumImpact();
              widget.onStartMatch(_config);
            },
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 26 : 38,
                vertical: compact ? 11 : 14,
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
                      fontSize: compact ? 15 : 17.5,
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
        fontSize: compact ? 9.2 : 10.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.3,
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
          horizontal: 8,
          vertical: compact ? 6 : 9,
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
              style: TextStyle(
                fontSize: compact ? 11.5 : 13.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                color: selected ? Colors.white : Colors.white.withValues(alpha: 0.72),
              ),
            ),
            Text(
              sub,
              style: TextStyle(
                fontSize: compact ? 7.5 : 8.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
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
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFFFFC13B).withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? const Color(0xFFFFC13B).withValues(alpha: 0.75)
                : Colors.white.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: compact ? 14 : 16,
              color: active ? const Color(0xFFFFD86A) : Colors.white54,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: compact ? 9.2 : 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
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

    // Sweeping golden/blue/magenta reality-TV stage beams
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

    // Subtle concentric arena floor motif in bottom center
    final c = Offset(size.width * 0.5, size.height * 1.06);
    final ringPaint = Paint()
      ..color = const Color(0xFFFFC13B).withValues(alpha: 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(c, size.height * 0.22 * i, ringPaint);
    }

    // Marquee twinkle dots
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
