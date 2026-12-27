import 'package:flutter/material.dart';
import '../game/task_clash_game.dart';
import '../models/game_config.dart';

class PauseOverlay extends StatelessWidget {
  final TaskClashGame game;

  const PauseOverlay({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF090214).withValues(alpha: 0.72),
      child: Center(
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF180930),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFFFC13B).withValues(alpha: 0.7),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 24,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'TASK PAUSED',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.8,
                  color: Color(0xFFFFDC6E),
                ),
              ),
              const SizedBox(height: 18),
              _PauseButton(
                label: 'RESUME',
                icon: Icons.play_arrow_rounded,
                primary: true,
                onTap: game.togglePause,
              ),
              const SizedBox(height: 10),
              _PauseButton(
                label: 'RESTART MATCH',
                icon: Icons.refresh_rounded,
                onTap: game.startNewMatch,
              ),
              const SizedBox(height: 10),
              _PauseButton(
                label: 'BACK TO HOME',
                icon: Icons.home_rounded,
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
    final isSplit = game.isSplit2P;
    final playerWon = winner == game.config.p1Team;
    final headline = isSplit
        ? '${winner.fullLabel} WINS!'
        : (playerWon ? 'VICTORY!' : 'EVICTED!');
    final sub = isSplit
        ? 'CHAMPIONS OF THE GARDEN AREA'
        : (playerWon
            ? '${winner.fullLabel} DOMINATED THE TASK!'
            : '${winner.fullLabel} WON THE TASK');

    return Container(
      color: const Color(0xFF090214).withValues(alpha: 0.78),
      child: Center(
        child: Container(
          width: 420,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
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
            border: Border.all(
              color: const Color(0xFFFFD047),
              width: 2.2,
            ),
            boxShadow: [
              BoxShadow(
                color: winner.primary.withValues(alpha: 0.35),
                blurRadius: 30,
              ),
            ],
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
                    letterSpacing: 1.4,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                headline,
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.0,
                  color: winner.glow,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _StatChip('FINAL', '${game.stats.blueScore} - ${game.stats.redScore}', const Color(0xFFFFD86A)),
                  const SizedBox(width: 10),
                  _StatChip('SHOVES', '${game.stats.shovesLanded}', const Color(0xFF42F5FF)),
                  const SizedBox(width: 10),
                  _StatChip('MIC DROPS', '${game.stats.micDropsUsed}', const Color(0xFFFF68D0)),
                ],
              ),
              const SizedBox(height: 18),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 8.5,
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
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          gradient: primary
              ? const LinearGradient(
                  colors: [Color(0xFFFFE169), Color(0xFFFF8F24)],
                )
              : null,
          color: primary ? null : Colors.white.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: primary
                ? Colors.white.withValues(alpha: 0.7)
                : Colors.white.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 19,
              color: primary ? const Color(0xFF1A0726) : Colors.white,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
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
