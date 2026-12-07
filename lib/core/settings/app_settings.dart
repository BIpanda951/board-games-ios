/// Режим отображения приложения.
enum AppThemeMode {
  color('color', 'Цветной режим'),
  eink('eink', 'Режим E-Ink');

  const AppThemeMode(this.wireName, this.russianTitle);

  final String wireName;
  final String russianTitle;
}

/// Настройки приложения.
class AppSettings {
  const AppSettings({
    required this.themeMode,
    required this.playerName,
  });

  final AppThemeMode themeMode;
  final String playerName;

  bool get eInkMode => themeMode == AppThemeMode.eink;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    String? playerName,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      playerName: playerName ?? this.playerName,
    );
  }
}
