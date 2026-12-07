/// Типы сообщений JSON-протокола v1.
abstract final class MessageType {
  static const String hello = 'hello';
  static const String welcome = 'welcome';
  static const String ping = 'ping';
  static const String pong = 'pong';
  static const String lobbyState = 'lobby_state';
  static const String selectGame = 'select_game';
  static const String startGame = 'start_game';
  static const String returnToLobby = 'return_to_lobby';
  static const String gameAction = 'game_action';
  static const String stateSnapshot = 'state_snapshot';
  static const String actionRejected = 'action_rejected';
  static const String offerDraw = 'offer_draw';
  static const String respondDraw = 'respond_draw';
  static const String resign = 'resign';
  static const String requestRematch = 'request_rematch';
  static const String respondRematch = 'respond_rematch';
  static const String leaveRoom = 'leave_room';
}
