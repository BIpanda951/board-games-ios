import 'package:flutter/material.dart';

import '../../features/settings/settings_screen.dart';
import '../theme/eink_route.dart';

/// Меню паузы во время игры (Настройки, Ничья, Сдаться, Сменить игру, Выйти).
Future<void> showGamePauseMenu({
  required BuildContext context,
  required bool eInkMode,
  required bool isHost,
  required bool supportsDrawOffer,
  required bool isGameOver,
  required VoidCallback onOfferDraw,
  required VoidCallback onResign,
  required VoidCallback onSwitchGame,
  required VoidCallback onExitRoom,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Меню игры'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                buildAppRoute<void>(
                  const SettingsScreen(),
                  eInkMode: eInkMode,
                ),
              );
            },
            icon: const Icon(Icons.settings),
            label: const Text('Настройки (экран E-Ink)'),
          ),
          if (supportsDrawOffer && !isGameOver) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                onOfferDraw();
              },
              icon: const Icon(Icons.handshake_outlined),
              label: const Text('Предложить ничью'),
            ),
          ],
          if (!isGameOver) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                onResign();
              },
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Сдаться'),
            ),
          ],
          if (isHost) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                onSwitchGame();
              },
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Сменить игру (общий стол)'),
            ),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              onExitRoom();
            },
            icon: const Icon(Icons.exit_to_app),
            label: const Text('Выйти из стола'),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    ),
  );
}
