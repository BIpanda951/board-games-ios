import 'dart:async';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../protocol/message_type.dart';
import '../protocol/protocol_message.dart';

/// WebSocket-клиент с автоматическим переподключением в пределах 60 секунд.
class ClientWsConnection {
  ClientWsConnection({
    required this.clientId,
    required this.playerName,
    required this.onConnected,
    required this.onMessage,
    required this.onReconnecting,
    required this.onDisconnectedPermanently,
  });

  final String clientId;
  final String playerName;
  final void Function() onConnected;
  final void Function(ProtocolMessage message) onMessage;
  final void Function(int secondsLeft) onReconnecting;
  final void Function(String reason) onDisconnectedPermanently;

  static const Duration pingInterval = Duration(seconds: 5);
  static const Duration staleTimeout = Duration(seconds: 15);
  static const int maxReconnectSeconds = 60;

  String? _host;
  int? _port;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  Timer? _countdownTimer;

  DateTime _lastHostActivity = DateTime.now();
  int _seq = 0;
  int _reconnectRemaining = 0;
  bool _manualClose = false;
  bool _hasConnectedOnce = false;

  bool get isConnected => _channel != null;

  Future<bool> connect({required String host, required int port}) async {
    _host = host;
    _port = port;
    _manualClose = false;
    return _openSocket(isInitialAttempt: true);
  }

  Future<bool> _openSocket({required bool isInitialAttempt}) async {
    final host = _host;
    final port = _port;
    if (host == null || port == null || _manualClose) {
      return false;
    }

    await _cleanupSocketOnly();
    try {
      final formattedHost = host.contains(':') && !host.startsWith('[')
          ? '[$host]'
          : host;
      final uri = Uri.parse('ws://$formattedHost:$port/ws');
      final channel = WebSocketChannel.connect(uri);
      await channel.ready.timeout(const Duration(seconds: 5));
      if (_manualClose) {
        await channel.sink.close();
        return false;
      }

      _channel = channel;
      _hasConnectedOnce = true;
      _lastHostActivity = DateTime.now();
      _stopReconnectTimers();

      _sub = channel.stream.listen(
        (dynamic raw) {
          if (raw is! String) {
            return;
          }
          final msg = ProtocolMessage.tryDecode(raw);
          if (msg == null) {
            return;
          }
          _lastHostActivity = DateTime.now();
          if (msg.type == MessageType.ping) {
            send(const ProtocolMessage(type: MessageType.pong));
            return;
          }
          if (msg.type == MessageType.pong) {
            return;
          }
          if (msg.type == MessageType.leaveRoom) {
            _manualClose = true;
            _stopReconnectTimers();
            unawaited(_cleanupSocketOnly());
            onDisconnectedPermanently('Хост закрыл игровой стол.');
            return;
          }
          onMessage(msg);
        },
        onDone: () {
          if (!_manualClose) {
            _handleConnectionDrop();
          }
        },
        onError: (_) {
          if (!_manualClose) {
            _handleConnectionDrop();
          }
        },
        cancelOnError: true,
      );

      send(
        ProtocolMessage(
          type: MessageType.hello,
          payload: <String, dynamic>{
            'clientId': clientId,
            'playerName': playerName,
          },
        ),
      );

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(pingInterval, (_) {
        if (_channel == null || _manualClose) {
          return;
        }
        final idle = DateTime.now().difference(_lastHostActivity);
        if (idle > staleTimeout) {
          _handleConnectionDrop();
          return;
        }
        send(const ProtocolMessage(type: MessageType.ping));
      });

      onConnected();
      return true;
    } catch (_) {
      await _cleanupSocketOnly();
      if (isInitialAttempt && !_hasConnectedOnce) {
        return false;
      }
      _handleConnectionDrop();
      return false;
    }
  }

  void _handleConnectionDrop() {
    if (_manualClose) {
      return;
    }
    unawaited(_cleanupSocketOnly());

    if (!_hasConnectedOnce) {
      onDisconnectedPermanently('Не удалось подключиться к столу.');
      return;
    }

    if (_countdownTimer != null) {
      return;
    }

    _reconnectRemaining = maxReconnectSeconds;
    onReconnecting(_reconnectRemaining);

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_manualClose) {
        timer.cancel();
        return;
      }
      _reconnectRemaining -= 1;
      if (_reconnectRemaining <= 0) {
        timer.cancel();
        _countdownTimer = null;
        _reconnectTimer?.cancel();
        _reconnectTimer = null;
        onDisconnectedPermanently(
          'Связь со столом потеряна более чем на 60 секунд.',
        );
      } else {
        onReconnecting(_reconnectRemaining);
      }
    });

    _reconnectTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_manualClose || _channel != null) {
        return;
      }
      unawaited(_openSocket(isInitialAttempt: false));
    });
  }

  void send(ProtocolMessage message) {
    final channel = _channel;
    if (channel == null || _manualClose) {
      return;
    }
    _seq += 1;
    final stamped = ProtocolMessage(
      v: message.v,
      type: message.type,
      seq: _seq,
      payload: message.payload,
    );
    try {
      channel.sink.add(stamped.encode());
    } catch (_) {}
  }

  void _stopReconnectTimers() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectRemaining = 0;
  }

  Future<void> _cleanupSocketOnly() async {
    _pingTimer?.cancel();
    _pingTimer = null;
    final sub = _sub;
    _sub = null;
    final channel = _channel;
    _channel = null;
    if (sub != null) {
      await sub.cancel();
    }
    if (channel != null) {
      try {
        await channel.sink.close();
      } catch (_) {}
    }
  }

  Future<void> disconnect({bool sendLeave = true}) async {
    _manualClose = true;
    _stopReconnectTimers();
    if (sendLeave && _channel != null) {
      try {
        _seq += 1;
        _channel!.sink.add(
          ProtocolMessage(type: MessageType.leaveRoom, seq: _seq).encode(),
        );
      } catch (_) {}
    }
    await _cleanupSocketOnly();
  }
}
