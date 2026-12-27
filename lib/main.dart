import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'game/task_clash_game.dart';
import 'models/game_config.dart';
import 'net/lan_multiplayer.dart';
import 'ui/home_screen.dart';
import 'ui/hud_overlay.dart';
import 'ui/lan_lobby_dialog.dart';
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
  LanSession? _activeLan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enforceFullscreen();
  }

  @override
  void dispose() {
    _activeLan?.close();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _enforceFullscreen();
    } else if (state == AppLifecycleState.paused && _activeGame != null) {
      if (!_activeGame!.isLan && _activeGame!.phaseNotifier.value == MatchPhase.playing) {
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
    _activeLan?.close();
    _activeLan = null;
    _enforceFullscreen();
    setState(() {
      _lastConfig = config;
      _activeGame = TaskClashGame(
        config: config.copyWith(networkRole: NetworkRole.none),
        onExitHome: _exitToHome,
      );
    });
  }

  void _startLanMatch(LanLaunchPayload payload) {
    _enforceFullscreen();
    _activeLan = payload.session;

    final game = TaskClashGame(
      config: payload.config,
      lanSession: payload.session,
      onExitHome: _exitToHome,
    );

    // Rebind active session callbacks straight into the live Flame game
    payload.session.onMessage = game.handleNetworkMessage;
    payload.session.onDisconnected = game.handlePeerDisconnected;

    setState(() {
      _lastConfig = payload.config.copyWith(
        controlScheme: ControlScheme.soloVsAi,
        networkRole: NetworkRole.none,
      );
      _activeGame = game;
    });
  }

  void _exitToHome() {
    _enforceFullscreen();
    _activeLan?.close();
    _activeLan = null;
    setState(() {
      if (_activeGame != null) {
        _lastConfig = _lastConfig.copyWith(
          hapticsEnabled: _activeGame!.hapticsNotifier.value,
          sfxEnabled: _activeGame!.sfxNotifier.value,
          voiceEnabled: _activeGame!.voiceNotifier.value,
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
        onStartLanMatch: _startLanMatch,
      );
    }

    return Scaffold(
      body: SizedBox.expand(
        child: Stack(
          fit: StackFit.expand,
          children: [
            GameWidget<TaskClashGame>(
              key: ObjectKey(game),
              game: game,
            ),
            HudOverlay(game: game),
            ValueListenableBuilder<MatchPhase>(
            valueListenable: game.phaseNotifier,
            builder: (context, phase, _) {
              if (phase == MatchPhase.paused) {
                return PauseOverlay(game: game);
              }
              if (phase == MatchPhase.matchOver) {
                return MatchOverOverlay(game: game);
              }
              return const IgnorePointer(child: SizedBox.expand());
            },
          ),
          ],
        ),
      ),
    );
  }
}
