import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';

/// Контроллер пользовательских настроек с сохранением в SharedPreferences.
class SettingsController extends ChangeNotifier {
  SettingsController()
      : _settings = AppSettings(
          themeMode: defaultThemeMode,
          playerName: defaultDeviceName,
        );

  static const String _eInkKey = 'e_ink_mode';
  static const String _playerNameKey = 'player_name';

  SharedPreferences? _prefs;
  AppSettings _settings;

  AppSettings get settings => _settings;
  AppThemeMode get themeMode => _settings.themeMode;
  bool get eInkMode => _settings.eInkMode;
  String get playerName => _settings.playerName;

  /// На Android (Digma Pro Moon 8) E-Ink режим включён по умолчанию.
  /// На iOS (iPad) и Windows Desktop — цветной режим по умолчанию.
  static AppThemeMode get defaultThemeMode {
    if (kIsWeb) {
      return AppThemeMode.color;
    }
    return Platform.isAndroid ? AppThemeMode.eink : AppThemeMode.color;
  }

  static String get defaultDeviceName {
    if (kIsWeb) {
      return 'Игрок';
    }
    if (Platform.isAndroid) {
      return 'Книга Digma';
    }
    if (Platform.isIOS) {
      return 'iPad';
    }
    if (Platform.isWindows) {
      return 'ПК Windows';
    }
    return 'Устройство';
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;

    final savedEInk = prefs.getBool(_eInkKey);
    final mode = savedEInk != null
        ? (savedEInk ? AppThemeMode.eink : AppThemeMode.color)
        : defaultThemeMode;
    if (savedEInk == null) {
      await prefs.setBool(_eInkKey, mode == AppThemeMode.eink);
    }

    final savedName = prefs.getString(_playerNameKey);
    final name = (savedName != null && savedName.trim().isNotEmpty)
        ? savedName.trim()
        : defaultDeviceName;
    if (savedName == null) {
      await prefs.setString(_playerNameKey, name);
    }

    _settings = AppSettings(themeMode: mode, playerName: name);
    notifyListeners();
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    if (_settings.themeMode == mode) {
      return;
    }
    _settings = _settings.copyWith(themeMode: mode);
    notifyListeners();
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setBool(_eInkKey, mode == AppThemeMode.eink);
  }

  Future<void> setEInkMode(bool enabled) {
    return setThemeMode(enabled ? AppThemeMode.eink : AppThemeMode.color);
  }

  Future<void> setPlayerName(String rawName) async {
    final trimmed = rawName.trim();
    final effective = trimmed.isEmpty ? defaultDeviceName : trimmed;
    if (_settings.playerName == effective) {
      return;
    }
    _settings = _settings.copyWith(playerName: effective);
    notifyListeners();
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setString(_playerNameKey, effective);
  }
}
