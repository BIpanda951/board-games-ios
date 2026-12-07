import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../../core/models/room_info.dart';
import '../../games/game_engine.dart';
import '../discovery/local_ip_helper.dart';
import '../discovery/mdns_service.dart';
import '../protocol/message_type.dart';
import '../protocol/protocol_message.dart';
import '../transport/client_ws_connection.dart';
import '../transport/host_ws_server.dart';

enum SessionPhase {
  idle,
  hostingLobby,
  joiningLobby,
  inGame,
}

typedef GameEngineFactory = GameEngine Function(
  GameType gameType, {
  Map<String, dynamic> options,
});

/// Центральный контроллер локальной сетевой сессии (лобби + авторитетный хост).
class GameSessionController extends ChangeNotifier {
  GameSessionController({required this.engineFactory});

  final GameEngineFactory engineFactory;
  final MdnsService _mdns = MdnsService();

  HostWsServer? _hostServer;
  ClientWsConnection? _clientConnection;
  GameEngine? _engine;

  SessionPhase _phase = SessionPhase.idle;
  PlayerRole _localRole = PlayerRole.host;
  GameType _selectedGame = GameType.chess;

  String _roomId = '';
  String _hostName = '';
  String _guestName = '';
  String? _localIp;
  int _port = 0;

  bool _guestConnected = false;
  int? _reconnectSecondsLeft;

  List<RoomInfo> _discoveredRooms = const <RoomInfo>[];
  Map<String, dynamic>? _currentSnapshot;
  Map<String, dynamic> _gameOptions = <String, dynamic>{};

  String? _bannerNotice;
  String? _errorNotice;
  bool _incomingDrawOffer = false;
  bool _outgoingDrawOfferPending = false;
  bool _incomingRematchOffer = false;
  bool _outgoingRematchOfferPending = false;
  bool _opponentLeftLobby = false;

  SessionPhase get phase => _phase;
  PlayerRole get localRole => _localRole;
  bool get isHost => _localRole == PlayerRole.host;
  GameType get selectedGame => _selectedGame;
  String get roomId => _roomId;
  String get hostName => _hostName;
  String get guestName => _guestName;
  String? get localIp => _localIp;
  int get port => _port;
  bool get guestConnected => _guestConnected;
  int? get reconnectSecondsLeft => _reconnectSecondsLeft;
  List<RoomInfo> get discoveredRooms => _discoveredRooms;
  Map<String, dynamic>? get currentSnapshot => _currentSnapshot;
  Map<String, dynamic> get gameOptions =>
      Map<String, dynamic>.unmodifiable(_gameOptions);
  String? get bannerNotice => _bannerNotice;
  String? get errorNotice => _errorNotice;
  bool get incomingDrawOffer => _incomingDrawOffer;
  bool get outgoingDrawOfferPending => _outgoingDrawOfferPending;
  bool get incomingRematchOffer => _incomingRematchOffer;
  bool get outgoingRematchOfferPending => _outgoingRematchOfferPending;
  bool get opponentLeftLobby => _opponentLeftLobby;

  void clearNotices() {
    if (_bannerNotice == null && _errorNotice == null) {
      return;
    }
    _bannerNotice = null;
    _errorNotice = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // ХОСТ: создание и управление столом
  // ---------------------------------------------------------------------------

  Future<bool> startHosting({
    required String playerName,
    GameType initialGame = GameType.chess,
  }) async {
    await leaveRoom();

    _localRole = PlayerRole.host;
    _selectedGame = initialGame;
    _hostName = playerName.trim().isEmpty ? 'Хост' : playerName.trim();
    _guestName = '';
    _guestConnected = false;
    _reconnectSecondsLeft = null;
    _opponentLeftLobby = false;
    _roomId = _randomHex(12);
    _errorNotice = null;
    _bannerNotice = null;

    final server = HostWsServer(
      onGuestConnected: _handleGuestConnected,
      onMessage: _handleHostIncomingMessage,
      onGuestWaitTick: (secondsLeft) {
        _reconnectSecondsLeft = secondsLeft;
        _guestConnected = false;
        notifyListeners();
      },
      onGuestTimedOut: () {
        _reconnectSecondsLeft = null;
        _guestConnected = false;
        _guestName = '';
        if (_phase == SessionPhase.inGame) {
          _bannerNotice = 'Соперник не переподключился за 60 секунд.';
        } else {
          _bannerNotice = 'Гость отключился.';
        }
        notifyListeners();
      },
      onGuestLeftPermanently: () {
        _reconnectSecondsLeft = null;
        _guestConnected = false;
        _guestName = '';
        _opponentLeftLobby = true;
        _incomingDrawOffer = false;
        _incomingRematchOffer = false;
        _bannerNotice = 'Соперник покинул стол.';
        notifyListeners();
      },
    );

    try {
      final boundPort = await server.start();
      _hostServer = server;
      _port = boundPort;
      _localIp = await LocalIpHelper.findLocalIpv4();
      _phase = SessionPhase.hostingLobby;
      notifyListeners();

      await _mdns.startBroadcast(
        serviceName: _hostName,
        port: boundPort,
        gameType: _selectedGame,
        roomId: _roomId,
        fallbackHostIp: _localIp,
      );
      return true;
    } catch (_) {
      await server.dispose();
      _errorNotice = 'Не удалось открыть локальный сервер.';
      _phase = SessionPhase.idle;
      notifyListeners();
      return false;
    }
  }

  void _handleGuestConnected({
    required String guestName,
    required bool resumed,
  }) {
    _guestName = guestName;
    _guestConnected = true;
    _reconnectSecondsLeft = null;
    _opponentLeftLobby = false;

    _hostServer?.send(
      ProtocolMessage(
        type: MessageType.welcome,
        payload: <String, dynamic>{
          'roomId': _roomId,
          'hostName': _hostName,
          'resumed': resumed,
        },
      ),
    );
    _sendLobbyStateToGuest();

    if (_phase == SessionPhase.inGame && _engine != null) {
      _hostServer?.send(
        ProtocolMessage(
          type: MessageType.stateSnapshot,
          payload: <String, dynamic>{
            'game': _selectedGame.wireName,
            'state': _engine!.serializeForRole(PlayerRole.guest),
          },
        ),
      );
      if (resumed) {
        _bannerNotice = 'Соперник переподключился.';
      }
    }
    notifyListeners();
  }

  Future<void> selectGame(GameType game) async {
    if (!isHost || _selectedGame == game) {
      return;
    }
    _selectedGame = game;
    _gameOptions = <String, dynamic>{};
    notifyListeners();

    if (_hostServer != null) {
      _hostServer!.send(
        ProtocolMessage(
          type: MessageType.selectGame,
          payload: <String, dynamic>{'game': game.wireName},
        ),
      );
      _sendLobbyStateToGuest();
      await _mdns.startBroadcast(
        serviceName: _hostName,
        port: _port,
        gameType: _selectedGame,
        roomId: _roomId,
        fallbackHostIp: _localIp,
      );
    }
  }

  void setGameOption(String key, dynamic value) {
    if (!isHost) {
      return;
    }
    _gameOptions[key] = value;
    _sendLobbyStateToGuest();
    notifyListeners();
  }

  void startGame() {
    if (!isHost || !_guestConnected) {
      return;
    }
    final engine = engineFactory(_selectedGame, options: _gameOptions);
    _engine = engine;
    _phase = SessionPhase.inGame;
    _clearRoundFlags();
    _currentSnapshot = engine.serializeForRole(PlayerRole.host);

    _hostServer?.send(
      ProtocolMessage(
        type: MessageType.startGame,
        payload: <String, dynamic>{
          'game': _selectedGame.wireName,
          'snapshot': engine.serializeForRole(PlayerRole.guest),
        },
      ),
    );
    notifyListeners();
  }

  void returnToLobby() {
    if (!isHost) {
      return;
    }
    _engine = null;
    _currentSnapshot = null;
    _phase = SessionPhase.hostingLobby;
    _clearRoundFlags();

    _hostServer?.send(
      const ProtocolMessage(
        type: MessageType.returnToLobby,
        payload: <String, dynamic>{'reason': 'switch_game'},
      ),
    );
    _sendLobbyStateToGuest();
    notifyListeners();
  }

  void _sendLobbyStateToGuest() {
    _hostServer?.send(
      ProtocolMessage(
        type: MessageType.lobbyState,
        payload: <String, dynamic>{
          'hostName': _hostName,
          'guestName': _guestName,
          'selectedGame': _selectedGame.wireName,
          'options': _gameOptions,
          'inGame': _phase == SessionPhase.inGame,
        },
      ),
    );
  }

  void _handleHostIncomingMessage(ProtocolMessage message) {
    switch (message.type) {
      case MessageType.gameAction:
        final engine = _engine;
        if (engine == null || _phase != SessionPhase.inGame) {
          return;
        }
        final action = message.payload['action'];
        if (action is! Map<String, dynamic>) {
          _hostServer?.send(
            const ProtocolMessage(
              type: MessageType.actionRejected,
              payload: <String, dynamic>{'reason': 'Некорректный формат хода'},
            ),
          );
          return;
        }
        final result = engine.applyAction(PlayerRole.guest, action);
        if (!result.ok) {
          _hostServer?.send(
            ProtocolMessage(
              type: MessageType.actionRejected,
              payload: <String, dynamic>{
                'reason': result.error ?? 'Недопустимый ход',
              },
            ),
          );
          return;
        }
        _syncSnapshotsFromHostEngine();

      case MessageType.offerDraw:
        if (_phase == SessionPhase.inGame &&
            _engine != null &&
            !_engine!.isGameOver &&
            _selectedGame.supportsDrawOffer) {
          _incomingDrawOffer = true;
          notifyListeners();
        }

      case MessageType.respondDraw:
        final accept = message.payload['accept'] == true;
        _outgoingDrawOfferPending = false;
        if (accept && _engine != null && !_engine!.isGameOver) {
          _engine!.applyDrawAgreement();
          _bannerNotice = 'Партия завершена ничьей по соглашению.';
          _syncSnapshotsFromHostEngine();
        } else {
          _bannerNotice = 'Соперник отклонил предложение ничьей.';
          notifyListeners();
        }

      case MessageType.resign:
        if (_engine != null && !_engine!.isGameOver) {
          _engine!.applyResign(PlayerRole.guest);
          _bannerNotice = 'Соперник сдался.';
          _syncSnapshotsFromHostEngine();
        }

      case MessageType.requestRematch:
        if (_phase == SessionPhase.inGame &&
            _engine != null &&
            _engine!.isGameOver) {
          _incomingRematchOffer = true;
          notifyListeners();
        }

      case MessageType.respondRematch:
        final accept = message.payload['accept'] == true;
        _outgoingRematchOfferPending = false;
        if (accept && _engine != null) {
          _engine!.reset(swapSides: true);
          _clearRoundFlags();
          _bannerNotice = 'Начат реванш (стороны поменялись).';
          _syncSnapshotsFromHostEngine();
        } else {
          _bannerNotice = 'Соперник отклонил реванш.';
          notifyListeners();
        }

      default:
        break;
    }
  }

  void _syncSnapshotsFromHostEngine() {
    final engine = _engine;
    if (engine == null) {
      return;
    }
    _currentSnapshot = engine.serializeForRole(PlayerRole.host);
    _hostServer?.send(
      ProtocolMessage(
        type: MessageType.stateSnapshot,
        payload: <String, dynamic>{
          'game': _selectedGame.wireName,
          'state': engine.serializeForRole(PlayerRole.guest),
        },
      ),
    );
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // КЛИЕНТ: поиск и подключение к столу
  // ---------------------------------------------------------------------------

  Future<void> startDiscovery() async {
    _discoveredRooms = const <RoomInfo>[];
    notifyListeners();
    await _mdns.startDiscovery((rooms) {
      _discoveredRooms = rooms;
      notifyListeners();
    });
  }

  Future<void> stopDiscovery() async {
    await _mdns.stopDiscovery();
  }

  Future<bool> joinRoom({
    required RoomInfo room,
    required String playerName,
  }) {
    return joinByAddress(
      host: room.hostAddress,
      port: room.port,
      playerName: playerName,
      initialGame: room.gameType,
      initialHostName: room.hostDeviceName,
    );
  }

  Future<bool> joinByAddress({
    required String host,
    required int port,
    required String playerName,
    GameType initialGame = GameType.chess,
    String initialHostName = 'Хост',
  }) async {
    await leaveRoom();

    _localRole = PlayerRole.guest;
    _selectedGame = initialGame;
    _hostName = initialHostName;
    _guestName = playerName.trim().isEmpty ? 'Гость' : playerName.trim();
    _guestConnected = false;
    _reconnectSecondsLeft = null;
    _opponentLeftLobby = false;
    _errorNotice = null;
    _bannerNotice = null;

    final conn = ClientWsConnection(
      clientId: _randomHex(16),
      playerName: _guestName,
      onConnected: () {
        _guestConnected = true;
        _reconnectSecondsLeft = null;
        if (_phase == SessionPhase.idle) {
          _phase = SessionPhase.joiningLobby;
        }
        notifyListeners();
      },
      onMessage: _handleClientIncomingMessage,
      onReconnecting: (secondsLeft) {
        _reconnectSecondsLeft = secondsLeft;
        notifyListeners();
      },
      onDisconnectedPermanently: (reason) {
        _reconnectSecondsLeft = null;
        _guestConnected = false;
        _opponentLeftLobby = true;
        _bannerNotice = reason;
        notifyListeners();
      },
    );

    final ok = await conn.connect(host: host.trim(), port: port);
    if (!ok) {
      await conn.disconnect(sendLeave: false);
      _errorNotice = 'Не удалось подключиться к $host:$port.';
      _phase = SessionPhase.idle;
      notifyListeners();
      return false;
    }

    _clientConnection = conn;
    await _mdns.stopDiscovery();
    notifyListeners();
    return true;
  }

  void _handleClientIncomingMessage(ProtocolMessage message) {
    switch (message.type) {
      case MessageType.welcome:
        _roomId = (message.payload['roomId'] as String?) ?? '';
        final host = (message.payload['hostName'] as String?)?.trim();
        if (host != null && host.isNotEmpty) {
          _hostName = host;
        }
        if (message.payload['resumed'] == true) {
          _bannerNotice = 'Соединение восстановлено.';
        }
        notifyListeners();

      case MessageType.lobbyState:
        final host = (message.payload['hostName'] as String?)?.trim();
        final guest = (message.payload['guestName'] as String?)?.trim();
        if (host != null && host.isNotEmpty) {
          _hostName = host;
        }
        if (guest != null && guest.isNotEmpty) {
          _guestName = guest;
        }
        _selectedGame = GameType.fromWireName(
          message.payload['selectedGame'] as String?,
        );
        final rawOptions = message.payload['options'];
        if (rawOptions is Map<String, dynamic>) {
          _gameOptions = Map<String, dynamic>.from(rawOptions);
        }
        final inGame = message.payload['inGame'] == true;
        _phase = inGame ? SessionPhase.inGame : SessionPhase.joiningLobby;
        notifyListeners();

      case MessageType.selectGame:
        _selectedGame = GameType.fromWireName(
          message.payload['game'] as String?,
        );
        notifyListeners();

      case MessageType.startGame:
        _selectedGame = GameType.fromWireName(
          message.payload['game'] as String?,
        );
        final snap = message.payload['snapshot'];
        if (snap is Map<String, dynamic>) {
          _currentSnapshot = snap;
        }
        _clearRoundFlags();
        _phase = SessionPhase.inGame;
        notifyListeners();

      case MessageType.returnToLobby:
        _currentSnapshot = null;
        _clearRoundFlags();
        _phase = SessionPhase.joiningLobby;
        _bannerNotice = 'Хост вернул стол в выбор игры.';
        notifyListeners();

      case MessageType.stateSnapshot:
        _selectedGame = GameType.fromWireName(
          message.payload['game'] as String?,
        );
        final state = message.payload['state'];
        if (state is Map<String, dynamic>) {
          _currentSnapshot = state;
        }
        _phase = SessionPhase.inGame;
        notifyListeners();

      case MessageType.actionRejected:
        _errorNotice =
            (message.payload['reason'] as String?) ?? 'Недопустимый ход';
        notifyListeners();

      case MessageType.offerDraw:
        _incomingDrawOffer = true;
        notifyListeners();

      case MessageType.respondDraw:
        _outgoingDrawOfferPending = false;
        if (message.payload['accept'] != true) {
          _bannerNotice = 'Соперник отклонил ничью.';
        }
        notifyListeners();

      case MessageType.requestRematch:
        _incomingRematchOffer = true;
        notifyListeners();

      case MessageType.respondRematch:
        _outgoingRematchOfferPending = false;
        if (message.payload['accept'] != true) {
          _bannerNotice = 'Соперник отклонил реванш.';
        }
        notifyListeners();

      default:
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // ИГРОВЫЕ ДЕЙСТВИЯ (ОБЩИЕ ДЛЯ ХОСТА И ГОСТЯ)
  // ---------------------------------------------------------------------------

  void sendGameAction(Map<String, dynamic> action) {
    if (_phase != SessionPhase.inGame) {
      return;
    }
    if (isHost) {
      final engine = _engine;
      if (engine == null) {
        return;
      }
      final result = engine.applyAction(PlayerRole.host, action);
      if (!result.ok) {
        _errorNotice = result.error ?? 'Недопустимый ход';
        notifyListeners();
        return;
      }
      _syncSnapshotsFromHostEngine();
    } else {
      _clientConnection?.send(
        ProtocolMessage(
          type: MessageType.gameAction,
          payload: <String, dynamic>{
            'game': _selectedGame.wireName,
            'action': action,
          },
        ),
      );
    }
  }

  void offerDraw() {
    if (_phase != SessionPhase.inGame || !_selectedGame.supportsDrawOffer) {
      return;
    }
    _outgoingDrawOfferPending = true;
    notifyListeners();
    if (isHost) {
      _hostServer?.send(
        const ProtocolMessage(
          type: MessageType.offerDraw,
          payload: <String, dynamic>{'from': 'host'},
        ),
      );
    } else {
      _clientConnection?.send(
        const ProtocolMessage(
          type: MessageType.offerDraw,
          payload: <String, dynamic>{'from': 'guest'},
        ),
      );
    }
  }

  void respondDraw(bool accept) {
    _incomingDrawOffer = false;
    if (isHost) {
      if (accept && _engine != null && !_engine!.isGameOver) {
        _engine!.applyDrawAgreement();
        _bannerNotice = 'Ничья по соглашению сторон.';
        _syncSnapshotsFromHostEngine();
      } else {
        _hostServer?.send(
          ProtocolMessage(
            type: MessageType.respondDraw,
            payload: <String, dynamic>{'accept': accept},
          ),
        );
        notifyListeners();
      }
    } else {
      _clientConnection?.send(
        ProtocolMessage(
          type: MessageType.respondDraw,
          payload: <String, dynamic>{'accept': accept},
        ),
      );
      notifyListeners();
    }
  }

  void resign() {
    if (_phase != SessionPhase.inGame) {
      return;
    }
    if (isHost) {
      if (_engine != null && !_engine!.isGameOver) {
        _engine!.applyResign(PlayerRole.host);
        _bannerNotice = 'Вы сдались.';
        _syncSnapshotsFromHostEngine();
      }
    } else {
      _clientConnection?.send(
        const ProtocolMessage(
          type: MessageType.resign,
          payload: <String, dynamic>{'from': 'guest'},
        ),
      );
    }
  }

  void requestRematch() {
    if (_phase != SessionPhase.inGame) {
      return;
    }
    _outgoingRematchOfferPending = true;
    notifyListeners();
    if (isHost) {
      _hostServer?.send(
        const ProtocolMessage(
          type: MessageType.requestRematch,
          payload: <String, dynamic>{'from': 'host'},
        ),
      );
    } else {
      _clientConnection?.send(
        const ProtocolMessage(
          type: MessageType.requestRematch,
          payload: <String, dynamic>{'from': 'guest'},
        ),
      );
    }
  }

  void respondRematch(bool accept) {
    _incomingRematchOffer = false;
    if (isHost) {
      if (accept && _engine != null) {
        _engine!.reset(swapSides: true);
        _clearRoundFlags();
        _bannerNotice = 'Начат реванш (стороны поменялись).';
        _syncSnapshotsFromHostEngine();
      } else {
        _hostServer?.send(
          ProtocolMessage(
            type: MessageType.respondRematch,
            payload: <String, dynamic>{'accept': accept},
          ),
        );
        notifyListeners();
      }
    } else {
      _clientConnection?.send(
        ProtocolMessage(
          type: MessageType.respondRematch,
          payload: <String, dynamic>{'accept': accept},
        ),
      );
      notifyListeners();
    }
  }

  Future<void> leaveRoom() async {
    await _mdns.stopBroadcast();
    await _mdns.stopDiscovery();

    final server = _hostServer;
    _hostServer = null;
    if (server != null) {
      await server.dispose(notifyLeave: true);
    }

    final client = _clientConnection;
    _clientConnection = null;
    if (client != null) {
      await client.disconnect(sendLeave: true);
    }

    _engine = null;
    _currentSnapshot = null;
    _phase = SessionPhase.idle;
    _guestConnected = false;
    _reconnectSecondsLeft = null;
    _guestName = '';
    _localIp = null;
    _port = 0;
    _opponentLeftLobby = false;
    _clearRoundFlags();
    notifyListeners();
  }

  void _clearRoundFlags() {
    _incomingDrawOffer = false;
    _outgoingDrawOfferPending = false;
    _incomingRematchOffer = false;
    _outgoingRematchOfferPending = false;
    _bannerNotice = null;
    _errorNotice = null;
  }

  String _randomHex(int length) {
    final rng = Random.secure();
    const chars = '0123456789abcdef';
    return List<String>.generate(
      length,
      (_) => chars[rng.nextInt(chars.length)],
    ).join();
  }

  @override
  void dispose() {
    _hostServer?.dispose(notifyLeave: false);
    _clientConnection?.disconnect(sendLeave: false);
    _mdns.stopBroadcast();
    _mdns.stopDiscovery();
    super.dispose();
  }
}
