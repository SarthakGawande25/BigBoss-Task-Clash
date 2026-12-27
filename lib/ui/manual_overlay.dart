import 'package:flutter/material.dart';
import '../models/fighter_profile.dart';
import '../models/game_config.dart';
import 'badge_painter.dart';

class ManualOverlay extends StatefulWidget {
  final VoidCallback onClose;

  const ManualOverlay({super.key, required this.onClose});

  @override
  State<ManualOverlay> createState() => _ManualOverlayState();
}

class _ManualOverlayState extends State<ManualOverlay> {
  int _tab = 0; // 0 = Guide, 1 = Fighters & Powers

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF070212).withValues(alpha: 0.88),
      child: Center(
        child: Container(
          width: 720,
          constraints: const BoxConstraints(maxHeight: 372),
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF16082E),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFFFC13B).withValues(alpha: 0.78),
              width: 1.8,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFFC13B).withValues(alpha: 0.2),
                blurRadius: 24,
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Icons.menu_book_rounded, color: Color(0xFFFFD86A), size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'PLAYER MANUAL',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        color: Color(0xFFFFE07A),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _tabChip('RULES & CONTROLS', 0),
                  const SizedBox(width: 6),
                  _tabChip('FIGHTERS & POWERS', 1),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: widget.onClose,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _tab == 0 ? _buildRulesTab() : _buildRosterTab(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabChip(String label, int index) {
    final active = _tab == index;
    return GestureDetector(
      onTap: () => setState(() => _tab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFFFFC13B).withValues(alpha: 0.25)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? const Color(0xFFFFD86A) : Colors.white.withValues(alpha: 0.16),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.6,
            color: active ? const Color(0xFFFFF0A6) : Colors.white60,
          ),
        ),
      ),
    );
  }

  Widget _buildRulesTab() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            children: [
              _infoCard(
                'OBJECTIVE — RING-OUT SHOWDOWN',
                Icons.emoji_events_rounded,
                const Color(0xFFFFD84D),
                'Knock rivals off the elevated glowing Garden Area stage so they tumble out and lose the round! First team to 3 KOs wins the match. Stay away from the red warning rim!',
              ),
              const SizedBox(height: 8),
              _infoCard(
                'TOUCH CONTROLS (MOBILE)',
                Icons.touch_app_rounded,
                const Color(0xFF42F5FF),
                '• Left thumb: Floating 360° Joystick — touch anywhere on the left.\n'
                '• Right arc: SHOVE (short dash burst), PWR (signature skill), and ULT (mega golden ultimate!).\n'
                '• Bottom EMOTE pill: Shout live catchphrase bubbles!',
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            children: [
              _infoCard(
                'GAME MODES & DIFFICULTY',
                Icons.sports_esports_rounded,
                const Color(0xFFFF68D0),
                '• 1v1 / 2v2: Solo duel or team clash with AI bots.\n'
                '• AI Difficulty: EASY (Chill), PRO (Tactical), LEGEND (Grand Finale dash-dodges, edge-traps & combos!).\n'
                '• 2P SPLIT: Same phone/tablet (P1 Left, P2 Right).\n'
                '• WI-FI PLAY: Host/Join 2 phones over same Wi-Fi or Hotspot!',
              ),
              const SizedBox(height: 8),
              _infoCard(
                'STATUS EFFECTS & KEYBOARD',
                Icons.flash_on_rounded,
                const Color(0xFF39FF9E),
                '• EMP / ROAST: Slows rival speed. ARMOR: Blocks knockback.\n'
                '• SPIN: Deflects dashes! MAGNET: Pulls in then flings out!\n'
                '• Emulator Keys: P1 WASD + Space/E/Q • P2 Arrows + Enter/Shift//',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoCard(String title, IconData icon, Color accent, String body) {
    return Expanded(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.045),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.42)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: accent),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Expanded(
              child: Text(
                body,
                style: TextStyle(
                  fontSize: 10.2,
                  height: 1.32,
                  color: Colors.white.withValues(alpha: 0.86),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRosterTab() {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 3.1,
      ),
      itemCount: FighterProfile.roster.length,
      itemBuilder: (context, i) {
        final p = FighterProfile.roster[i];
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.045),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.accent.withValues(alpha: 0.48)),
          ),
          child: Row(
            children: [
              CustomPaint(
                size: const Size.square(44),
                painter: FighterBadgePainter(profile: p, team: TeamSide.blue),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Text(
                          p.name,
                          style: const TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            p.seasonBadge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 7.5,
                              fontWeight: FontWeight.w900,
                              color: p.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'PWR: ${p.powerName} • ULT: ${p.ultName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 8.6,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFFFE57F),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '"${p.introLine}"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 8.4,
                        fontStyle: FontStyle.italic,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
