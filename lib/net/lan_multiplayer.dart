import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Zero-plugin local Wi-Fi / Hotspot LAN multiplayer session.
/// Works seamlessly when both phones are on the same Wi-Fi or one phone's hotspot.
class DiscoveredRoom {
  final String hostName;
  final String hostIp;
  final int port;
  final String mode;
  final String hostProfileId;
  DateTime lastSeen;

  DiscoveredRoom({
    required this.hostName,
    required this.hostIp,
    required this.port,
    required this.mode,
    required this.hostProfileId,
    required this.lastSeen,
  });
}

class LanSession {
  static const int defaultPort = 45454;
  static const int discoveryPort = 45455;

  final bool isHost;
  void Function(Map<String, dynamic> msg) onMessage;
  void Function(String reason)? onDisconnected;
  final void Function(Socket peer)? onPeerConnected;

  ServerSocket? _server;
  Socket? _peerSocket;
  RawDatagramSocket? _beaconSocket;
  Timer? _beaconTimer;
  StreamSubscription<String>? _readSub;
  bool _closed = false;
  final StringBuffer _lineBuffer = StringBuffer();

  LanSession({
    required this.isHost,
    required this.onMessage,
    this.onDisconnected,
    this.onPeerConnected,
  });

  bool get isConnected => _peerSocket != null && !_closed;

  int get boundPort => _server?.port ?? defaultPort;

  static Future<String> getLocalIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      String? fallback;
      for (final iface in interfaces) {
        final lower = iface.name.toLowerCase();
        for (final addr in iface.addresses) {
          if (addr.isLoopback) continue;
          if (lower.contains('wlan') || lower.contains('ap') || lower.contains('swlan') || lower.contains('en')) {
            return addr.address;
          }
          fallback ??= addr.address;
        }
      }
      return fallback ?? '127.0.0.1';
    } catch (_) {
      return '127.0.0.1';
    }
  }

  /// Starts hosting a LAN game room on TCP [port] and broadcasts UDP discovery beacons.
  Future<void> startHost({
    required String hostName,
    required String mode,
    required String hostProfileId,
    int port = defaultPort,
    bool enableBeacon = true,
  }) async {
    _server = await ServerSocket.bind(InternetAddress.anyIPv4, port, shared: true);
    _server!.listen((socket) {
      if (_peerSocket != null) {
        // Already full (1v1/2v2 P2 slot taken)
        socket.destroy();
        return;
      }
      _attachPeer(socket);
      onPeerConnected?.call(socket);
      _stopBeacon();
    });

    if (enableBeacon) {
      try {
        final ip = await getLocalIpv4();
        _beaconSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        _beaconSocket!.broadcastEnabled = true;
        final payload = utf8.encode(jsonEncode({
          'app': 'bb_task_clash',
          'name': hostName,
          'ip': ip,
          'port': _server!.port,
          'mode': mode,
          'profile': hostProfileId,
        }));
        void sendBeacon() {
          if (_closed || _peerSocket != null) return;
          try {
            _beaconSocket?.send(payload, InternetAddress('255.255.255.255'), discoveryPort);
          } catch (_) {
            // Some hotspot interfaces block broadcast; manual IP fallback handles those cleanly.
          }
        }
        sendBeacon();
        _beaconTimer = Timer.periodic(const Duration(milliseconds: 1100), (_) => sendBeacon());
      } catch (_) {
        // Manual IP connection still works without UDP beacon.
      }
    }
  }

  /// Connects as a client directly to a host IP and port.
  Future<void> connectToHost(String hostIp, {int port = defaultPort}) async {
    final socket = await Socket.connect(
      hostIp.trim(),
      port,
      timeout: const Duration(seconds: 5),
    );
    _attachPeer(socket);
    onPeerConnected?.call(socket);
  }

  void _attachPeer(Socket socket) {
    socket.setOption(SocketOption.tcpNoDelay, true);
    _peerSocket = socket;
    _lineBuffer.clear();
    _readSub = socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .listen(
      (chunk) {
        _lineBuffer.write(chunk);
        final raw = _lineBuffer.toString();
        final lines = raw.split('\n');
        _lineBuffer.clear();
        // Keep trailing incomplete fragment for the next TCP chunk
        _lineBuffer.write(lines.removeLast());
        for (final line in lines) {
          final trimmed = line.trim();
          if (trimmed.isEmpty) continue;
          try {
            final decoded = jsonDecode(trimmed);
            if (decoded is Map<String, dynamic>) {
              onMessage(decoded);
            }
          } catch (_) {
            // Ignore malformed line safely
          }
        }
      },
      onError: (_) => _handleDisconnect('Connection lost'),
      onDone: () => _handleDisconnect('Opponent disconnected'),
      cancelOnError: true,
    );
  }

  void send(Map<String, dynamic> msg) {
    final sock = _peerSocket;
    if (sock == null || _closed) return;
    try {
      sock.write('${jsonEncode(msg)}\n');
    } catch (_) {
      _handleDisconnect('Send failed');
    }
  }

  void _stopBeacon() {
    _beaconTimer?.cancel();
    _beaconTimer = null;
    _beaconSocket?.close();
    _beaconSocket = null;
  }

  void _handleDisconnect(String reason) {
    if (_closed) return;
    _closed = true;
    _stopBeacon();
    _readSub?.cancel();
    _peerSocket?.destroy();
    _peerSocket = null;
    _server?.close();
    _server = null;
    onDisconnected?.call(reason);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _stopBeacon();
    _readSub?.cancel();
    _peerSocket?.destroy();
    _peerSocket = null;
    _server?.close();
    _server = null;
  }
}

/// Listens for nearby LAN rooms broadcasting on [LanSession.discoveryPort].
class LanRoomScanner {
  RawDatagramSocket? _socket;
  final Map<String, DiscoveredRoom> _rooms = {};
  final void Function(List<DiscoveredRoom> rooms) onUpdate;
  Timer? _pruneTimer;

  LanRoomScanner({required this.onUpdate});

  Future<void> start() async {
    try {
      _socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        LanSession.discoveryPort,
        reuseAddress: true,
      );
      _socket!.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = _socket?.receive();
        if (dg == null) return;
        try {
          final data = jsonDecode(utf8.decode(dg.data));
          if (data is Map && data['app'] == 'bb_task_clash') {
            final ip = (data['ip'] as String?) ?? dg.address.address;
            final port = (data['port'] as int?) ?? LanSession.defaultPort;
            final key = '$ip:$port';
            _rooms[key] = DiscoveredRoom(
              hostName: (data['name'] as String?) ?? 'HOUSEMATE',
              hostIp: ip,
              port: port,
              mode: (data['mode'] as String?) ?? '1v1',
              hostProfileId: (data['profile'] as String?) ?? 'scoutop',
              lastSeen: DateTime.now(),
            );
            onUpdate(_sorted());
          }
        } catch (_) {}
      });
      _pruneTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        final now = DateTime.now();
        _rooms.removeWhere((_, r) => now.difference(r.lastSeen).inSeconds > 5);
        onUpdate(_sorted());
      });
    } catch (_) {
      // Discovery unavailable; user can still connect via manual host IP.
    }
  }

  List<DiscoveredRoom> _sorted() => _rooms.values.toList()
    ..sort((a, b) => b.lastSeen.compareTo(a.lastSeen));

  void stop() {
    _pruneTimer?.cancel();
    _pruneTimer = null;
    _socket?.close();
    _socket = null;
  }
}
