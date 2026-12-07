import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';

/// Контроллер пользовательских настроек с сохранением в SharedPreferences.
class SettingsController extends ChangeNotifier {
  SettingsController()
      : _settings = AppSettings(
          eInkMode: defaultEInkMode,
          playerName: defaultDeviceName,
        );

  static const String _eInkKey = 'e_ink_mode';
  static const String _playerNameKey = 'player_name';

  SharedPreferences? _prefs;
  AppSettings _settings;

  AppSettings get settings => _settings;
  bool get eInkMode => _settings.eInkMode;
  String get playerName => _settings.playerName;

  /// На Android (Digma Pro Moon 8) E-Ink режим включён по умолчанию.
  /// На iOS (iPad) и Windows Desktop — выключен по умолчанию.
  static bool get defaultEInkMode {
    if (kIsWeb) {
      return false;
    }
    return Platform.isAndroid;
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
    final eInk = savedEInk ?? defaultEInkMode;
    if (savedEInk == null) {
      await prefs.setBool(_eInkKey, eInk);
    }

    final savedName = prefs.getString(_playerNameKey);
    final name = (savedName != null && savedName.trim().isNotEmpty)
        ? savedName.trim()
        : defaultDeviceName;
    if (savedName == null) {
      await prefs.setString(_playerNameKey, name);
    }

    _settings = AppSettings(eInkMode: eInk, playerName: name);
    notifyListeners();
  }

  Future<void> setEInkMode(bool enabled) async {
    if (_settings.eInkMode == enabled) {
      return;
    }
    _settings = _settings.copyWith(eInkMode: enabled);
    notifyListeners();
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setBool(_eInkKey, enabled);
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
