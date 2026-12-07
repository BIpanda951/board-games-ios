import 'package:board_games/core/models/game_type.dart';
import 'package:board_games/core/models/player_role.dart';
import 'package:board_games/core/settings/app_settings.dart';
import 'package:board_games/core/settings/settings_controller.dart';
import 'package:board_games/core/theme/app_theme.dart';
import 'package:board_games/features/home/home_screen.dart';
import 'package:board_games/features/lobby/host_lobby_screen.dart';
import 'package:board_games/features/settings/settings_screen.dart';
import 'package:board_games/games/battleship/battleship_view.dart';
import 'package:board_games/games/checkers/checkers_view.dart';
import 'package:board_games/games/chess/chess_view.dart';
import 'package:board_games/games/durak/durak_view.dart';
import 'package:board_games/games/game_factory.dart';
import 'package:board_games/games/munchkin/munchkin_view.dart';
import 'package:board_games/games/poker/poker_view.dart';
import 'package:board_games/games/uno101/uno101_view.dart';
import 'package:board_games/network/session/game_session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _noop() {}
void _noopAction(Map<String, dynamic> _) {}

void main() {
  const viewports = <Size>[
    Size(768, 1024),
    Size(1024, 768),
    Size(1024, 1366),
    Size(1366, 1024),
  ];

  Future<SettingsController> buildSettings(AppThemeMode mode) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'e_ink_mode': mode == AppThemeMode.eink,
    });
    final ctrl = SettingsController();
    await ctrl.load();
    await ctrl.setThemeMode(mode);
    return ctrl;
  }

  Future<void> pumpAndVerifyNoErrors({
    required WidgetTester tester,
    required String label,
    required Size size,
    required AppThemeMode mode,
    required SettingsController settings,
    required GameSessionController session,
    required Widget child,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final errors = <FlutterErrorDetails>[];
    final prevHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
    };
    try {
      await tester.pumpWidget(
        MultiProvider(
          providers: <ChangeNotifierProvider<ChangeNotifier>>[
            ChangeNotifierProvider<SettingsController>.value(value: settings),
            ChangeNotifierProvider<GameSessionController>.value(value: session),
          ],
          child: MaterialApp(
            theme: AppTheme.build(themeMode: mode),
            home: child,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
    } finally {
      FlutterError.onError = prevHandler;
    }

    expect(
      errors,
      isEmpty,
      reason: '[$label] Ошибка вёрстки/переполнения при $size и $mode:\n'
          '${errors.map((e) => e.exceptionAsString()).join('\n')}',
    );
  }

  testWidgets('Экраны меню и настроек без переполнения во всех 4 форматах и 2 темах', (
    tester,
  ) async {
    for (final mode in AppThemeMode.values) {
      final settings = await buildSettings(mode);
      final session = GameSessionController(engineFactory: createGameEngine);

      for (final size in viewports) {
        await pumpAndVerifyNoErrors(
          tester: tester,
          label: 'HomeScreen',
          size: size,
          mode: mode,
          settings: settings,
          session: session,
          child: const HomeScreen(),
        );
        await pumpAndVerifyNoErrors(
          tester: tester,
          label: 'HostLobbyScreen',
          size: size,
          mode: mode,
          settings: settings,
          session: session,
          child: const HostLobbyScreen(),
        );
        await pumpAndVerifyNoErrors(
          tester: tester,
          label: 'SettingsScreen',
          size: size,
          mode: mode,
          settings: settings,
          session: session,
          child: const SettingsScreen(),
        );
      }
    }
  });

  testWidgets('Все 7 игровых экранов без переполнения и без тумблера E-Ink на 4 разрешениях', (
    tester,
  ) async {
    for (final mode in AppThemeMode.values) {
      final settings = await buildSettings(mode);
      final session = GameSessionController(engineFactory: createGameEngine);
      final eInk = mode == AppThemeMode.eink;

      for (final game in GameType.values) {
        final engine = createGameEngine(game);
        final snap = engine.serializeForRole(PlayerRole.host);

        late final Widget gameWidget;
        switch (game) {
          case GameType.chess:
            gameWidget = ChessView(
              snapshot: snap,
              eInkMode: eInk,
              myName: 'Игрок 1',
              opponentName: 'Игрок 2',
              onAction: _noopAction,
              onResign: _noop,
              onOfferDraw: _noop,
              onOpenMenu: _noop,
            );
          case GameType.checkers:
            gameWidget = CheckersView(
              snapshot: snap,
              eInkMode: eInk,
              myName: 'Игрок 1',
              opponentName: 'Игрок 2',
              onAction: _noopAction,
              onResign: _noop,
              onOfferDraw: _noop,
              onOpenMenu: _noop,
            );
          case GameType.battleship:
            gameWidget = BattleshipView(
              snapshot: snap,
              eInkMode: eInk,
              onAction: _noopAction,
            );
          case GameType.poker:
            gameWidget = PokerView(
              snapshot: snap,
              eInkMode: eInk,
              myName: 'Игрок 1',
              opponentName: 'Игрок 2',
              onAction: _noopAction,
            );
          case GameType.durak:
            gameWidget = DurakView(
              snapshot: snap,
              eInkMode: eInk,
              myName: 'Игрок 1',
              opponentName: 'Игрок 2',
              onAction: _noopAction,
            );
          case GameType.uno101:
            gameWidget = Uno101View(
              snapshot: snap,
              eInkMode: eInk,
              myName: 'Игрок 1',
              opponentName: 'Игрок 2',
              onAction: _noopAction,
            );
          case GameType.munchkin:
            gameWidget = MunchkinView(
              snapshot: snap,
              eInkMode: eInk,
              myName: 'Игрок 1',
              opponentName: 'Игрок 2',
              onAction: _noopAction,
            );
        }

        for (final size in viewports) {
          await pumpAndVerifyNoErrors(
            tester: tester,
            label: game.russianTitle,
            size: size,
            mode: mode,
            settings: settings,
            session: session,
            child: Scaffold(body: SafeArea(child: gameWidget)),
          );
          expect(
            find.byType(Switch),
            findsNothing,
            reason: 'В игре ${game.name} не должно быть тумблера E-Ink!',
          );
        }
      }
    }
  });
}
