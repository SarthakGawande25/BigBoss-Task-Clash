import 'package:flutter/material.dart';
import '../game/task_clash_game.dart';
import '../models/game_config.dart';
import 'manual_overlay.dart';

class PauseOverlay extends StatefulWidget {
  final TaskClashGame game;

  const PauseOverlay({super.key, required this.game});

  @override
  State<PauseOverlay> createState() => _PauseOverlayState();
}

class _PauseOverlayState extends State<PauseOverlay> {
  bool _showManual = false;

  TaskClashGame get game => widget.game;

  @override
  Widget build(BuildContext context) {
    if (_showManual) {
      return ManualOverlay(onClose: () => setState(() => _showManual = false));
    }

    final dc = game.disconnectMessageNotifier.value;
    return Container(
      color: const Color(0xFF090214).withValues(alpha: 0.72),
      child: Center(
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF180930),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFFFC13B).withValues(alpha: 0.72), width: 2),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.55), blurRadius: 24)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                dc != null ? 'DISCONNECTED' : 'TASK PAUSED',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.8,
                  color: dc != null ? const Color(0xFFFF6E6E) : const Color(0xFFFFDC6E),
                ),
              ),
              if (dc != null) ...[
                const SizedBox(height: 6),
                Text(dc, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.white70)),
              ],
              const SizedBox(height: 14),
              if (dc == null) ...[
                _PauseButton(
                  label: 'RESUME',
                  icon: Icons.play_arrow_rounded,
                  primary: true,
                  onTap: game.togglePause,
                ),
                const SizedBox(height: 8),
                _PauseButton(
                  label: 'PLAYER MANUAL',
                  icon: Icons.menu_book_rounded,
                  onTap: () => setState(() => _showManual = true),
                ),
                const SizedBox(height: 8),
                _PauseButton(
                  label: 'RESTART MATCH',
                  icon: Icons.refresh_rounded,
                  onTap: game.startNewMatch,
                ),
                const SizedBox(height: 8),
              ],
              _PauseButton(
                label: 'BACK TO HOME',
                icon: Icons.home_rounded,
                primary: dc != null,
                onTap: game.onExitHome,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MatchOverOverlay extends StatelessWidget {
  final TaskClashGame game;

  const MatchOverOverlay({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    final winner = game.stats.winner ?? TeamSide.blue;
    final localTeam = game.isLanClient ? TeamSide.red : game.config.p1Team;
    final playerWon = winner == localTeam;
    final headline = game.isSplit2P
        ? '${winner.fullLabel} WINS!'
        : (playerWon ? 'VICTORY!' : 'EVICTED!');
    final sub = game.isSplit2P
        ? 'CHAMPIONS OF THE GARDEN AREA'
        : (playerWon
            ? '${winner.fullLabel} DOMINATED (${game.config.difficulty.label})!'
            : '${winner.fullLabel} WON THE TASK');

    return Container(
      color: const Color(0xFF090214).withValues(alpha: 0.78),
      child: Center(
        child: Container(
          width: 460,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(const Color(0xFF1B0A38), winner.primary, 0.25)!,
                const Color(0xFF120624),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFFFD047), width: 2.2),
            boxShadow: [BoxShadow(color: winner.primary.withValues(alpha: 0.35), blurRadius: 30)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                decoration: BoxDecoration(
                  color: winner.primary.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: winner.glow.withValues(alpha: 0.8)),
                ),
                child: Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                headline,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.0,
                  color: winner.glow,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _StatChip('FINAL', '${game.stats.blueScore}-${game.stats.redScore}', const Color(0xFFFFD86A)),
                  const SizedBox(width: 8),
                  _StatChip('SHOVES', '${game.stats.shovesLanded}', const Color(0xFF42F5FF)),
                  const SizedBox(width: 8),
                  _StatChip('POWERS', '${game.stats.powersUsed}', const Color(0xFFFF68D0)),
                  const SizedBox(width: 8),
                  _StatChip('ULTS', '${game.stats.ultimatesUsed}', const Color(0xFFFFD84D)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _PauseButton(
                      label: 'REMATCH',
                      icon: Icons.replay_rounded,
                      primary: true,
                      onTap: game.startNewMatch,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PauseButton(
                      label: 'HOME',
                      icon: Icons.home_rounded,
                      onTap: game.onExitHome,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatChip(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
          Text(
            label,
            style: TextStyle(
              fontSize: 8.2,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: Colors.white.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }
}

class _PauseButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  const _PauseButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          gradient: primary
              ? const LinearGradient(colors: [Color(0xFFFFE169), Color(0xFFFF8F24)])
              : null,
          color: primary ? null : Colors.white.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: primary ? Colors.white.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: primary ? const Color(0xFF1A0726) : Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
                color: primary ? const Color(0xFF1A0726) : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
