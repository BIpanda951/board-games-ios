import 'game_type.dart';

/// Информация об обнаруженном столе в локальной сети.
class RoomInfo {
  const RoomInfo({
    required this.id,
    required this.name,
    required this.hostAddress,
    required this.port,
    required this.gameType,
    required this.hostDeviceName,
  });

  final String id;
  final String name;
  final String hostAddress;
  final int port;
  final GameType gameType;
  final String hostDeviceName;

  RoomInfo copyWith({
    String? id,
    String? name,
    String? hostAddress,
    int? port,
    GameType? gameType,
    String? hostDeviceName,
  }) {
    return RoomInfo(
      id: id ?? this.id,
      name: name ?? this.name,
      hostAddress: hostAddress ?? this.hostAddress,
      port: port ?? this.port,
      gameType: gameType ?? this.gameType,
      hostDeviceName: hostDeviceName ?? this.hostDeviceName,
    );
  }
}
