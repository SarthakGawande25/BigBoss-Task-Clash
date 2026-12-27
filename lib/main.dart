import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'game/task_clash_game.dart';
import 'models/game_config.dart';
import 'ui/home_screen.dart';
import 'ui/hud_overlay.dart';
import 'ui/match_overlays.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const TaskClashApp());
}

class TaskClashApp extends StatelessWidget {
  const TaskClashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bigg Boss: Task Clash',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0318),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFFC13B),
          secondary: Color(0xFF1CC8FF),
          surface: Color(0xFF16082E),
        ),
      ),
      home: const _GameShell(),
    );
  }
}

class _GameShell extends StatefulWidget {
  const _GameShell();

  @override
  State<_GameShell> createState() => _GameShellState();
}

class _GameShellState extends State<_GameShell> with WidgetsBindingObserver {
  MatchConfig _lastConfig = const MatchConfig();
  TaskClashGame? _activeGame;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enforceFullscreen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _enforceFullscreen();
    } else if (state == AppLifecycleState.paused && _activeGame != null) {
      if (_activeGame!.phaseNotifier.value == MatchPhase.playing) {
        _activeGame!.togglePause();
      }
    }
  }

  void _enforceFullscreen() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _startMatch(MatchConfig config) {
    _enforceFullscreen();
    setState(() {
      _lastConfig = config;
      _activeGame = TaskClashGame(
        config: config,
        onExitHome: _exitToHome,
      );
    });
  }

  void _exitToHome() {
    _enforceFullscreen();
    setState(() {
      if (_activeGame != null) {
        _lastConfig = _lastConfig.copyWith(
          hapticsEnabled: _activeGame!.hapticsNotifier.value,
        );
      }
      _activeGame = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final game = _activeGame;
    if (game == null) {
      return HomeScreen(
        initialConfig: _lastConfig,
        onStartMatch: _startMatch,
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: GameWidget<TaskClashGame>(
              key: ObjectKey(game),
              game: game,
            ),
          ),
          Positioned.fill(child: HudOverlay(game: game)),
          ValueListenableBuilder<MatchPhase>(
            valueListenable: game.phaseNotifier,
            builder: (context, phase, _) {
              if (phase == MatchPhase.paused) {
                return PauseOverlay(game: game);
              }
              if (phase == MatchPhase.matchOver) {
                return MatchOverOverlay(game: game);
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
    );
  }
}
