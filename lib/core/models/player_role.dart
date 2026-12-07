/// Роль игрока в локальной сессии.
enum PlayerRole {
  host('host', 'Хост'),
  guest('guest', 'Гость');

  const PlayerRole(this.wireName, this.russianLabel);

  final String wireName;
  final String russianLabel;

  PlayerRole get opposite =>
      this == PlayerRole.host ? PlayerRole.guest : PlayerRole.host;

  static PlayerRole fromWireName(String? value) {
    return value == 'guest' ? PlayerRole.guest : PlayerRole.host;
  }
}
