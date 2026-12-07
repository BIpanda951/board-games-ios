import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/eink_route.dart';
import '../../network/session/game_session_controller.dart';
import '../lobby/host_lobby_screen.dart';
import '../lobby/join_lobby_screen.dart';
import '../settings/settings_screen.dart';

/// Главный экран выбора роли: «Создать стол» или «Найти стол».
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final eInk = settings.eInkMode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Настольные игры по Wi-Fi'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Настройки',
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.of(context).push(
                buildAppRoute<void>(
                  const SettingsScreen(),
                  eInkMode: eInk,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: eInk
                          ? AppTheme.eInkBackground
                          : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: eInk
                            ? AppTheme.eInkForeground
                            : AppTheme.standardBorder,
                        width: eInk ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Игра вдвоём в одной сети Wi-Fi',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Устройство: ${settings.playerName}',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Шахматы • Русские шашки • Морской бой • Покер (Холдем)',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 60,
                    child: FilledButton.icon(
                      onPressed: () => _openHostLobby(context),
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text('Создать стол'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 60,
                    child: OutlinedButton.icon(
                      onPressed: () => _openJoinLobby(context),
                      icon: const Icon(Icons.wifi_find),
                      label: const Text('Найти стол'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Один игрок создаёт стол, второй нажимает «Найти стол» и подключается в одно касание.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openHostLobby(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final session = context.read<GameSessionController>();
    final ok = await session.startHosting(playerName: settings.playerName);
    if (!context.mounted) {
      return;
    }
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(session.errorNotice ?? 'Не удалось создать стол'),
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      buildAppRoute<void>(
        const HostLobbyScreen(),
        eInkMode: settings.eInkMode,
      ),
    );
  }

  Future<void> _openJoinLobby(BuildContext context) async {
    final settings = context.read<SettingsController>();
    await Navigator.of(context).push(
      buildAppRoute<void>(
        const JoinLobbyScreen(),
        eInkMode: settings.eInkMode,
      ),
    );
  }
}
