import 'package:flutter/material.dart';
import '../game/task_clash_game.dart';
import '../models/game_config.dart';

class HudOverlay extends StatelessWidget {
  final TaskClashGame game;

  const HudOverlay({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    final target = game.config.targetKos;
    return SafeArea(
      child: Stack(
        children: [
          // Top compact scoreboard bar
          Positioned(
            top: 8,
            left: 14,
            right: 14,
            child: Row(
              children: [
                // Home / back button
                _HudIconButton(
                  icon: Icons.home_rounded,
                  onTap: game.onExitHome,
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<bool>(
                  valueListenable: game.hapticsNotifier,
                  builder: (context, on, _) => _HudIconButton(
                    icon: on ? Icons.vibration : Icons.phonelink_erase,
                    onTap: game.toggleHaptics,
                    accent: on ? const Color(0xFFFFD86A) : Colors.white54,
                  ),
                ),
                const Spacer(),
                // Center scoreboard capsule: BLUE [• • •] R1 [• • •] RED
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF120624).withValues(alpha: 0.86),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: const Color(0xFFFFC13B).withValues(alpha: 0.65),
                      width: 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'BLUE',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                          color: TeamSide.blue.glow,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ValueListenableBuilder<int>(
                        valueListenable: game.blueScoreNotifier,
                        builder: (context, score, _) => _ScorePips(
                          score: score,
                          total: target,
                          color: TeamSide.blue.primary,
                          reverse: false,
                        ),
                      ),
                      const SizedBox(width: 12),
                      ValueListenableBuilder<int>(
                        valueListenable: game.roundNotifier,
                        builder: (context, round, _) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFFD64D), Color(0xFFFF8F24)],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'R$round',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF160624),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ValueListenableBuilder<int>(
                        valueListenable: game.redScoreNotifier,
                        builder: (context, score, _) => _ScorePips(
                          score: score,
                          total: target,
                          color: TeamSide.red.primary,
                          reverse: true,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'RED',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                          color: TeamSide.red.glow,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                _HudIconButton(
                  icon: Icons.refresh_rounded,
                  onTap: game.startNewMatch,
                ),
                const SizedBox(width: 8),
                _HudIconButton(
                  icon: Icons.pause_rounded,
                  onTap: game.togglePause,
                ),
              ],
            ),
          ),

          // Center countdown / KO banner
          IgnorePointer(
            child: Center(
              child: ValueListenableBuilder<String>(
                valueListenable: game.bannerNotifier,
                builder: (context, text, _) {
                  if (text.isEmpty) return const SizedBox.shrink();
                  return ValueListenableBuilder<Color>(
                    valueListenable: game.bannerColorNotifier,
                    builder: (context, color, _) {
                      return TweenAnimationBuilder<double>(
                        key: ValueKey(text),
                        tween: Tween(begin: 0.65, end: 1.0),
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutBack,
                        builder: (context, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0E041F).withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: color.withValues(alpha: 0.85),
                              width: 2.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: color.withValues(alpha: 0.35),
                                blurRadius: 20,
                              ),
                            ],
                          ),
                          child: Text(
                            text,
                            style: TextStyle(
                              fontSize: text.length <= 2 ? 44 : 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.0,
                              color: color,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScorePips extends StatelessWidget {
  final int score;
  final int total;
  final Color color;
  final bool reverse;

  const _ScorePips({
    required this.score,
    required this.total,
    required this.color,
    required this.reverse,
  });

  @override
  Widget build(BuildContext context) {
    final pips = List.generate(total, (i) {
      final index = reverse ? (total - 1 - i) : i;
      final filled = index < score;
      return Container(
        width: 14,
        height: 14,
        margin: const EdgeInsets.symmetric(horizontal: 2.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? color : Colors.white.withValues(alpha: 0.14),
          border: Border.all(
            color: filled ? Colors.white : Colors.white.withValues(alpha: 0.25),
            width: 1.5,
          ),
          boxShadow: filled
              ? [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 8)]
              : null,
        ),
      );
    });
    return Row(mainAxisSize: MainAxisSize.min, children: pips);
  }
}

class _HudIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? accent;

  const _HudIconButton({
    required this.icon,
    required this.onTap,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xFF14072A).withValues(alpha: 0.80),
          shape: BoxShape.circle,
          border: Border.all(
            color: (accent ?? const Color(0xFFFFC13B)).withValues(alpha: 0.55),
            width: 1.4,
          ),
        ),
        child: Icon(icon, size: 19, color: accent ?? Colors.white),
      ),
    );
  }
}
