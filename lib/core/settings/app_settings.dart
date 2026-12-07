/// Настройки приложения.
class AppSettings {
  const AppSettings({
    required this.eInkMode,
    required this.playerName,
  });

  final bool eInkMode;
  final String playerName;

  AppSettings copyWith({
    bool? eInkMode,
    String? playerName,
  }) {
    return AppSettings(
      eInkMode: eInkMode ?? this.eInkMode,
      playerName: playerName ?? this.playerName,
    );
  }
}
