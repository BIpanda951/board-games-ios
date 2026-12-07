import 'dart:async';
import 'dart:io';

import '../protocol/message_type.dart';
import '../protocol/protocol_message.dart';

/// Локальный WebSocket-сервер авторитетного хоста с удержанием комнаты 60 с.
class HostWsServer {
  HostWsServer({
    required this.onGuestConnected,
    required this.onMessage,
    required this.onGuestWaitTick,
    required this.onGuestTimedOut,
    required this.onGuestLeftPermanently,
  });

  final void Function({required String guestName, required bool resumed})
      onGuestConnected;
  final void Function(ProtocolMessage message) onMessage;
  final void Function(int secondsRemaining) onGuestWaitTick;
  final VoidCallback onGuestTimedOut;
  final VoidCallback onGuestLeftPermanently;

  static const Duration pingInterval = Duration(seconds: 5);
  static const Duration staleTimeout = Duration(seconds: 15);
  static const int reconnectGraceSeconds = 60;

  HttpServer? _server;
  WebSocket? _guestSocket;
  StreamSubscription<dynamic>? _socketSub;
  Timer? _pingTimer;
  Timer? _graceTimer;

  String? _activeClientId;
  String? _guestName;
  DateTime _lastGuestActivity = DateTime.now();
  int _seq = 0;
  int _graceRemaining = 0;
  bool _closed = false;

  int get port => _server?.port ?? 0;
  bool get isGuestConnected => _guestSocket != null;
  bool get hasReservedGuest => _activeClientId != null;

  Future<int> start() async {
    _closed = false;
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _server = server;
    server.listen(_handleHttpRequest);
    return server.port;
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    if (_closed) {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
      return;
    }
    if (!WebSocketTransformer.isUpgradeRequest(request)) {
      request.response.statusCode = HttpStatus.badRequest;
      await request.response.close();
      return;
    }

    final socket = await WebSocketTransformer.upgrade(request);
    _attachCandidateSocket(socket);
  }

  void _attachCandidateSocket(WebSocket socket) {
    bool identified = false;
    late final StreamSubscription<dynamic> sub;

    sub = socket.listen(
      (dynamic raw) {
        if (raw is! String) {
          return;
        }
        final msg = ProtocolMessage.tryDecode(raw);
        if (msg == null) {
          return;
        }

        if (!identified) {
          if (msg.type != MessageType.hello) {
            return;
          }
          final clientId = (msg.payload['clientId'] as String?)?.trim() ?? '';
          final playerName =
              (msg.payload['playerName'] as String?)?.trim() ?? 'Гость';
          if (clientId.isEmpty) {
            _sendRaw(
              socket,
              const ProtocolMessage(
                type: MessageType.actionRejected,
                payload: <String, dynamic>{'reason': 'Некорректный клиент'},
              ),
            );
            unawaited(socket.close());
            return;
          }

          if (_activeClientId != null && _activeClientId != clientId) {
            _sendRaw(
              socket,
              const ProtocolMessage(
                type: MessageType.actionRejected,
                payload: <String, dynamic>{'reason': 'Стол уже занят'},
              ),
            );
            unawaited(socket.close());
            return;
          }

          identified = true;
          final resumed = _activeClientId == clientId;
          _activeClientId = clientId;
          _guestName = playerName.isEmpty ? 'Гость' : playerName;

          _replaceActiveSocket(socket, sub);
          onGuestConnected(guestName: _guestName!, resumed: resumed);
          return;
        }

        _lastGuestActivity = DateTime.now();
        if (msg.type == MessageType.ping) {
          send(const ProtocolMessage(type: MessageType.pong));
          return;
        }
        if (msg.type == MessageType.pong) {
          return;
        }
        if (msg.type == MessageType.leaveRoom) {
          _clearGuestSession();
          onGuestLeftPermanently();
          return;
        }
        onMessage(msg);
      },
      onDone: () {
        if (identical(socket, _guestSocket)) {
          _onUnexpectedDisconnect();
        }
      },
      onError: (_) {
        if (identical(socket, _guestSocket)) {
          _onUnexpectedDisconnect();
        }
      },
      cancelOnError: true,
    );
  }

  void _replaceActiveSocket(
    WebSocket socket,
    StreamSubscription<dynamic> sub,
  ) {
    _graceTimer?.cancel();
    _graceTimer = null;
    _graceRemaining = 0;

    final oldSub = _socketSub;
    final oldSocket = _guestSocket;
    _socketSub = sub;
    _guestSocket = socket;
    _lastGuestActivity = DateTime.now();

    if (oldSub != null && !identical(oldSub, sub)) {
      unawaited(oldSub.cancel());
    }
    if (oldSocket != null && !identical(oldSocket, socket)) {
      unawaited(oldSocket.close());
    }

    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(pingInterval, (_) {
      final active = _guestSocket;
      if (active == null || _closed) {
        return;
      }
      final idle = DateTime.now().difference(_lastGuestActivity);
      if (idle > staleTimeout) {
        _onUnexpectedDisconnect();
        return;
      }
      send(const ProtocolMessage(type: MessageType.ping));
    });
  }

  void _onUnexpectedDisconnect() {
    if (_closed || _activeClientId == null) {
      return;
    }
    _pingTimer?.cancel();
    _pingTimer = null;

    final oldSub = _socketSub;
    final oldSocket = _guestSocket;
    _socketSub = null;
    _guestSocket = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }
    if (oldSocket != null) {
      unawaited(oldSocket.close());
    }

    if (_graceTimer != null) {
      return;
    }

    _graceRemaining = reconnectGraceSeconds;
    onGuestWaitTick(_graceRemaining);
    _graceTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_closed) {
        timer.cancel();
        return;
      }
      _graceRemaining -= 1;
      if (_graceRemaining <= 0) {
        timer.cancel();
        _graceTimer = null;
        _activeClientId = null;
        _guestName = null;
        onGuestTimedOut();
      } else {
        onGuestWaitTick(_graceRemaining);
      }
    });
  }

  void _clearGuestSession() {
    _graceTimer?.cancel();
    _graceTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _activeClientId = null;
    _guestName = null;
    final oldSub = _socketSub;
    final oldSocket = _guestSocket;
    _socketSub = null;
    _guestSocket = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }
    if (oldSocket != null) {
      unawaited(oldSocket.close());
    }
  }

  void send(ProtocolMessage message) {
    final socket = _guestSocket;
    if (socket == null || _closed) {
      return;
    }
    _seq += 1;
    final stamped = ProtocolMessage(
      v: message.v,
      type: message.type,
      seq: _seq,
      payload: message.payload,
    );
    _sendRaw(socket, stamped);
  }

  void _sendRaw(WebSocket socket, ProtocolMessage message) {
    try {
      socket.add(message.encode());
    } catch (_) {}
  }

  Future<void> dispose({bool notifyLeave = false}) async {
    if (_closed) {
      return;
    }
    if (notifyLeave && _guestSocket != null) {
      send(const ProtocolMessage(type: MessageType.leaveRoom));
    }
    _closed = true;
    _clearGuestSession();
    final server = _server;
    _server = null;
    if (server != null) {
      await server.close(force: true);
    }
  }
}

typedef VoidCallback = void Function();
