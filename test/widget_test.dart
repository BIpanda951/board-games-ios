import 'package:board_games/app.dart';
import 'package:board_games/core/settings/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Главное меню и переключение режима E-Ink в настройках', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = SettingsController();
    await settings.load();

    await tester.pumpWidget(BoardGamesApp(settingsController: settings));
    await tester.pumpAndSettle();

    expect(find.text('Создать стол'), findsOneWidget);
    expect(find.text('Найти стол'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    expect(find.text('Режим электронной книги (E-Ink)'), findsOneWidget);
    final initial = settings.eInkMode;
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(settings.eInkMode, !initial);
  });
}
