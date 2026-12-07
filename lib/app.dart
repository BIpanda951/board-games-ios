import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/settings/settings_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';
import 'games/game_factory.dart';
import 'network/session/game_session_controller.dart';

class BoardGamesApp extends StatelessWidget {
  const BoardGamesApp({
    super.key,
    required this.settingsController,
  });

  final SettingsController settingsController;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: <ChangeNotifierProvider<ChangeNotifier>>[
        ChangeNotifierProvider<SettingsController>.value(
          value: settingsController,
        ),
        ChangeNotifierProvider<GameSessionController>(
          create: (_) => GameSessionController(
            engineFactory: createGameEngine,
          ),
        ),
      ],
      child: Consumer<SettingsController>(
        builder: (context, settings, _) {
          return MaterialApp(
            title: 'Настольные игры по Wi-Fi',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(themeMode: settings.themeMode),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
