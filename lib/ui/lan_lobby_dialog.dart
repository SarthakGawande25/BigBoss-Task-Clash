import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/fighter_profile.dart';
import '../models/game_config.dart';
import '../net/lan_multiplayer.dart';
import 'badge_painter.dart';

class LanLaunchPayload {
  final MatchConfig config;
  final LanSession session;

  const LanLaunchPayload({
    required this.config,
    required this.session,
  });
}

/// Sleek landscape Wi-Fi / Hotspot LAN Multiplayer Lobby.
/// Lets two Android phones connect directly on the same Wi-Fi or hotspot
/// with zero internet servers required.
class LanLobbyOverlay extends StatefulWidget {
  final MatchConfig baseConfig;
  final VoidCallback onClose;
  final ValueChanged<LanLaunchPayload> onConnected;

  const LanLobbyOverlay({
    super.key,
    required this.baseConfig,
    required this.onClose,
    required this.onConnected,
  });

  @override
  State<LanLobbyOverlay> createState() => _LanLobbyOverlayState();
}

class _LanLobbyOverlayState extends State<LanLobbyOverlay> {
  final TextEditingController _ipController = TextEditingController();
  LanRoomScanner? _scanner;
  LanSession? _pendingSession;
  List<DiscoveredRoom> _rooms = [];
  String _localIp = 'Checking...';
  String _status = 'Pick HOST or JOIN on the same Wi-Fi / Hotspot';
  bool _hosting = false;
  bool _connecting = false;
  bool _handedOff = false;

  @override
  void initState() {
    super.initState();
    _initNetwork();
  }

  Future<void> _initNetwork() async {
    final ip = await LanSession.getLocalIpv4();
    if (!mounted) return;
    setState(() => _localIp = ip);
    _scanner = LanRoomScanner(
      onUpdate: (rooms) {
        if (!mounted) return;
        setState(() => _rooms = rooms);
      },
    );
    await _scanner!.start();
  }

  @override
  void dispose() {
    _scanner?.stop();
    if (!_handedOff) {
      _pendingSession?.close();
    }
    _ipController.dispose();
    super.dispose();
  }

  Future<void> _startHosting() async {
    if (_hosting || _connecting) return;
    _pendingSession?.close();
    final modeStr = widget.baseConfig.mode == GameMode.twoVsTwo ? '2v2' : '1v1';
    late LanSession session;
    session = LanSession(
      isHost: true,
      onMessage: (msg) {
        if (msg['t'] == 'hello' && !_handedOff && mounted) {
          final guestProfile = (msg['profile'] as String?) ?? 'mcstan';
          final guestName = (msg['name'] as String?) ?? 'FRIEND';
          _handedOff = true;
          _scanner?.stop();
          // Reply with host config
          session.send({
            't': 'start',
            'mode': modeStr,
            'p1Profile': widget.baseConfig.p1ProfileId,
            'p2Profile': guestProfile,
          });
          widget.onConnected(
            LanLaunchPayload(
              config: widget.baseConfig.copyWith(
                controlScheme: ControlScheme.lanMultiplayer,
                networkRole: NetworkRole.host,
                p1Team: TeamSide.blue,
                p2ProfileId: guestProfile,
                p2Name: guestName,
              ),
              session: session,
            ),
          );
        }
      },
      onPeerConnected: (_) {
        if (mounted) {
          setState(() => _status = 'Player connected! Starting task...');
        }
      },
      onDisconnected: (reason) {
        if (!_handedOff && mounted) {
          setState(() {
            _hosting = false;
            _status = reason;
          });
        }
      },
    );

    try {
      await session.startHost(
        hostName: FighterProfile.byId(widget.baseConfig.p1ProfileId).name,
        mode: modeStr,
        hostProfileId: widget.baseConfig.p1ProfileId,
      );
      if (!mounted) {
        session.close();
        return;
      }
      setState(() {
        _pendingSession = session;
        _hosting = true;
        _status = 'Hosting on $_localIp • Waiting for friend...';
      });
    } catch (e) {
      session.close();
      if (mounted) {
        setState(() => _status = 'Could not host room: $e');
      }
    }
  }

  Future<void> _joinIp(String ip, {int port = LanSession.defaultPort}) async {
    final trimmed = ip.trim();
    if (trimmed.isEmpty || _connecting) return;
    _pendingSession?.close();
    setState(() {
      _hosting = false;
      _connecting = true;
      _status = 'Connecting to $trimmed...';
    });

    late LanSession session;
    session = LanSession(
      isHost: false,
      onMessage: (msg) {
        if (msg['t'] == 'start' && !_handedOff && mounted) {
          final modeStr = (msg['mode'] as String?) ?? '1v1';
          final p1Profile = (msg['p1Profile'] as String?) ?? 'scoutop';
          final p2Profile = (msg['p2Profile'] as String?) ?? widget.baseConfig.p1ProfileId;
          _handedOff = true;
          _scanner?.stop();
          widget.onConnected(
            LanLaunchPayload(
              config: widget.baseConfig.copyWith(
                mode: modeStr == '2v2' ? GameMode.twoVsTwo : GameMode.oneVsOne,
                controlScheme: ControlScheme.lanMultiplayer,
                networkRole: NetworkRole.client,
                p1Team: TeamSide.blue,
                p1ProfileId: p1Profile,
                p2ProfileId: p2Profile,
              ),
              session: session,
            ),
          );
        }
      },
      onPeerConnected: (_) {
        session.send({
          't': 'hello',
          'profile': widget.baseConfig.p1ProfileId,
          'name': FighterProfile.byId(widget.baseConfig.p1ProfileId).name,
        });
        if (mounted) {
          setState(() => _status = 'Connected! Waiting for host to launch...');
        }
      },
      onDisconnected: (reason) {
        if (!_handedOff && mounted) {
          setState(() {
            _connecting = false;
            _status = reason;
          });
        }
      },
    );

    try {
      await session.connectToHost(trimmed, port: port);
      if (!mounted) {
        session.close();
        return;
      }
      _pendingSession = session;
    } catch (_) {
      session.close();
      if (mounted) {
        setState(() {
          _connecting = false;
          _status = 'Could not reach $trimmed. Check same Wi-Fi / Hotspot!';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final myProfile = FighterProfile.byId(widget.baseConfig.p1ProfileId);

    return Container(
      color: const Color(0xFF070212).withValues(alpha: 0.84),
      child: Center(
        child: Container(
          width: 660,
          constraints: const BoxConstraints(maxHeight: 356),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF16082E),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFFFC13B).withValues(alpha: 0.72), width: 1.8),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF42F5FF).withValues(alpha: 0.18),
                blurRadius: 24,
              ),
            ],
          ),
          child: Column(
            children: [
              // Header
              Row(
                children: [
                  const Icon(Icons.wifi_tethering_rounded, color: Color(0xFF42F5FF), size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    'CONNECT WITH A FRIEND (WI-FI / HOTSPOT)',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: Color(0xFFFFE07A),
                    ),
                  ),
                  const Spacer(),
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
              const SizedBox(height: 8),
              // Two-column Host / Join layout
              Expanded(
                child: Row(
                  children: [
                    // HOST PANEL
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _hosting
                                ? const Color(0xFF39FF9E)
                                : const Color(0xFF1CC8FF).withValues(alpha: 0.45),
                            width: _hosting ? 2 : 1.2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                CustomPaint(
                                  size: const Size.square(34),
                                  painter: FighterBadgePainter(
                                    profile: myProfile,
                                    team: TeamSide.blue,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'HOST ROOM (P1 BLUE)',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF42F5FF),
                                        ),
                                      ),
                                      Text(
                                        '${myProfile.name} • ${widget.baseConfig.mode == GameMode.twoVsTwo ? '2v2' : '1v1'}',
                                        style: const TextStyle(fontSize: 10, color: Colors.white70),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0E041F),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                              ),
                              child: Row(
                                children: [
                                  const Text(
                                    'IP:',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white54,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _localIp,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.8,
                                        color: Color(0xFFFFE066),
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      Clipboard.setData(ClipboardData(text: _localIp));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Host IP copied!'),
                                          duration: Duration(seconds: 1),
                                        ),
                                      );
                                    },
                                    child: const Icon(Icons.copy_rounded, size: 15, color: Colors.white70),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: _startHosting,
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: _hosting
                                        ? [const Color(0xFF39FF9E), const Color(0xFF0FA866)]
                                        : [const Color(0xFF1CC8FF), const Color(0xFF0078D4)],
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Center(
                                  child: Text(
                                    _hosting ? 'WAITING FOR FRIEND...' : 'CREATE ROOM',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.9,
                                      color: Color(0xFF0C051C),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // JOIN PANEL
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFFF4263).withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'JOIN ROOM (P2 RED)',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFFF7A91),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 34,
                                    child: TextField(
                                      controller: _ipController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(fontSize: 12.5, color: Colors.white),
                                      decoration: InputDecoration(
                                        hintText: 'Host IP (e.g. 192.168.1.5)',
                                        hintStyle: const TextStyle(fontSize: 10.5, color: Colors.white38),
                                        filled: true,
                                        fillColor: const Color(0xFF0E041F),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => _joinIp(_ipController.text),
                                  child: Container(
                                    height: 34,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [Color(0xFFFF7A91), Color(0xFFFF385C)],
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Center(
                                      child: Text(
                                        'JOIN',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'NEARBY ROOMS',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                                color: Colors.white54,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Expanded(
                              child: _rooms.isEmpty
                                  ? Center(
                                      child: Text(
                                        'Scanning same Wi-Fi / Hotspot...',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.white.withValues(alpha: 0.45),
                                        ),
                                      ),
                                    )
                                  : ListView.builder(
                                      itemCount: _rooms.length,
                                      itemBuilder: (context, i) {
                                        final r = _rooms[i];
                                        return GestureDetector(
                                          onTap: () => _joinIp(r.hostIp, port: r.port),
                                          child: Container(
                                            margin: const EdgeInsets.only(bottom: 4),
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF28104B),
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(
                                                color: const Color(0xFFFFC13B).withValues(alpha: 0.5),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Text(
                                                  '${r.hostName} • ${r.mode}',
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                const Spacer(),
                                                Text(
                                                  r.hostIp,
                                                  style: const TextStyle(
                                                    fontSize: 9.5,
                                                    color: Color(0xFFFFE066),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Status bar
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E041F),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _status,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _hosting
                        ? const Color(0xFF39FF9E)
                        : Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
