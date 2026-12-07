import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/game_type.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/eink_route.dart';
import '../../network/session/game_session_controller.dart';
import '../game_shell/game_screen.dart';

/// Экран ожидания хоста: выбор игры, настроек режима, статус гостя и IP:порт.
class HostLobbyScreen extends StatefulWidget {
  const HostLobbyScreen({super.key});

  @override
  State<HostLobbyScreen> createState() => _HostLobbyScreenState();
}

class _HostLobbyScreenState extends State<HostLobbyScreen> {
  bool _navigatedToGame = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.watch<GameSessionController>();
    if (!_navigatedToGame && session.phase == SessionPhase.inGame) {
      _navigatedToGame = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        final eInk = context.read<SettingsController>().eInkMode;
        Navigator.of(context)
            .push(buildAppRoute<void>(const GameScreen(), eInkMode: eInk))
            .then((_) {
          _navigatedToGame = false;
        });
      });
    }
  }

  Future<void> _leaveLobby() async {
    final session = context.read<GameSessionController>();
    await session.leaveRoom();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<GameSessionController>();
    final eInk = context.watch<SettingsController>().eInkMode;
    final ipText = session.localIp != null
        ? '${session.localIp}:${session.port}'
        : 'порт ${session.port}';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _leaveLobby();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Игровой стол (Хост)'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _leaveLobby,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _GuestStatusCard(
                      guestConnected: session.guestConnected,
                      guestName: session.guestName,
                      reconnectSecondsLeft: session.reconnectSecondsLeft,
                      eInkMode: eInk,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Выберите игру',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.separated(
                        itemCount: GameType.values.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final game = GameType.values[index];
                          final selected = session.selectedGame == game;
                          return _GameSelectTile(
                            game: game,
                            selected: selected,
                            eInkMode: eInk,
                            onTap: () => session.selectGame(game),
                          );
                        },
                      ),
                    ),
                    if (session.selectedGame == GameType.poker) ...<Widget>[
                      const SizedBox(height: 8),
                      _PokerLobbyOptions(
                        options: session.gameOptions,
                        eInkMode: eInk,
                        onOptionChanged: session.setGameOption,
                      ),
                    ],
                    if (session.selectedGame == GameType.durak) ...<Widget>[
                      const SizedBox(height: 8),
                      _DurakLobbyOptions(
                        options: session.gameOptions,
                        eInkMode: eInk,
                        onOptionChanged: session.setGameOption,
                      ),
                    ],
                    if (session.selectedGame == GameType.uno101) ...<Widget>[
                      const SizedBox(height: 8),
                      _Uno101LobbyOptions(
                        options: session.gameOptions,
                        eInkMode: eInk,
                        onOptionChanged: session.setGameOption,
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: session.guestConnected
                            ? () => session.startGame()
                            : null,
                        child: Text(
                          session.guestConnected
                              ? 'Начать игру: ${session.selectedGame.russianTitle}'
                              : 'Ожидание подключения второго игрока...',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Адрес стола (если потребуется ручной ввод): $ipText',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: eInk
                            ? AppTheme.eInkForeground
                            : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuestStatusCard extends StatelessWidget {
  const _GuestStatusCard({
    required this.guestConnected,
    required this.guestName,
    required this.reconnectSecondsLeft,
    required this.eInkMode,
  });

  final bool guestConnected;
  final String guestName;
  final int? reconnectSecondsLeft;
  final bool eInkMode;

  @override
  Widget build(BuildContext context) {
    final String title;
    final IconData icon;
    if (guestConnected) {
      title = 'Игрок подключён: $guestName';
      icon = Icons.check_circle_outline;
    } else if (reconnectSecondsLeft != null) {
      title =
          'Соперник отключился. Ожидание переподключения: $reconnectSecondsLeft с';
      icon = Icons.wifi_off;
    } else {
      title = 'Стол открыт в сети Wi-Fi. Ожидание второго игрока...';
      icon = Icons.wifi_tethering;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: guestConnected && eInkMode
            ? AppTheme.eInkDarkSquare
            : (eInkMode ? AppTheme.eInkBackground : Colors.white),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: eInkMode ? AppTheme.eInkForeground : AppTheme.standardBorder,
          width: eInkMode ? 2 : 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _GameSelectTile extends StatelessWidget {
  const _GameSelectTile({
    required this.game,
    required this.selected,
    required this.eInkMode,
    required this.onTap,
  });

  final GameType game;
  final bool selected;
  final bool eInkMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = selected
        ? (eInkMode
            ? AppTheme.eInkDarkSquare
            : Theme.of(context).colorScheme.primary.withValues(alpha: 0.12))
        : (eInkMode ? AppTheme.eInkBackground : Colors.white);

    final borderColor = selected
        ? (eInkMode
            ? AppTheme.eInkForeground
            : Theme.of(context).colorScheme.primary)
        : (eInkMode ? AppTheme.eInkForeground : AppTheme.standardBorder);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: borderColor,
            width: selected || eInkMode ? 2 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    game.russianTitle,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    game.russianDescription,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PokerLobbyOptions extends StatelessWidget {
  const _PokerLobbyOptions({
    required this.options,
    required this.eInkMode,
    required this.onOptionChanged,
  });

  final Map<String, dynamic> options;
  final bool eInkMode;
  final void Function(String key, dynamic value) onOptionChanged;

  @override
  Widget build(BuildContext context) {
    final stack = (options['startingStack'] as int?) ?? 1000;
    final blindInc = (options['blindIncreaseHands'] as int?) ?? 0;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: eInkMode ? Colors.black : AppTheme.standardBorder,
          width: eInkMode ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Настройки покера:',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Text('Стек:', style: TextStyle(fontSize: 12)),
              for (final s in const <int>[500, 1000, 2000, 5000])
                ChoiceChip(
                  label: Text('$s'),
                  selected: stack == s,
                  onSelected: (_) => onOptionChanged('startingStack', s),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Text('Рост блайндов:', style: TextStyle(fontSize: 12)),
              for (final b in const <(int, String)>[
                (0, 'Выкл'),
                (5, '5 раздач'),
                (10, '10 раздач'),
              ])
                ChoiceChip(
                  label: Text(b.$2),
                  selected: blindInc == b.$1,
                  onSelected: (_) => onOptionChanged('blindIncreaseHands', b.$1),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DurakLobbyOptions extends StatelessWidget {
  const _DurakLobbyOptions({
    required this.options,
    required this.eInkMode,
    required this.onOptionChanged,
  });

  final Map<String, dynamic> options;
  final bool eInkMode;
  final void Function(String key, dynamic value) onOptionChanged;

  @override
  Widget build(BuildContext context) {
    final mode = (options['durakMode'] as String?) ?? 'throw_in';
    final deckSize = (options['durakDeckSize'] as int?) ?? 36;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: eInkMode ? Colors.black : AppTheme.standardBorder,
          width: eInkMode ? 2 : 1,
        ),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          const Text(
            'Дурак:',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          ChoiceChip(
            label: const Text('Подкидной'),
            selected: mode == 'throw_in',
            onSelected: (_) => onOptionChanged('durakMode', 'throw_in'),
          ),
          ChoiceChip(
            label: const Text('Переводной'),
            selected: mode == 'transfer',
            onSelected: (_) => onOptionChanged('durakMode', 'transfer'),
          ),
          ChoiceChip(
            label: const Text('36 карт'),
            selected: deckSize == 36,
            onSelected: (_) => onOptionChanged('durakDeckSize', 36),
          ),
          ChoiceChip(
            label: const Text('24 карты'),
            selected: deckSize == 24,
            onSelected: (_) => onOptionChanged('durakDeckSize', 24),
          ),
        ],
      ),
    );
  }
}

class _Uno101LobbyOptions extends StatelessWidget {
  const _Uno101LobbyOptions({
    required this.options,
    required this.eInkMode,
    required this.onOptionChanged,
  });

  final Map<String, dynamic> options;
  final bool eInkMode;
  final void Function(String key, dynamic value) onOptionChanged;

  @override
  Widget build(BuildContext context) {
    final variant = (options['unoVariant'] as String?) ?? 'uno';

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: eInkMode ? Colors.black : AppTheme.standardBorder,
          width: eInkMode ? 2 : 1,
        ),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          const Text(
            'Режим:',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          ChoiceChip(
            label: const Text('UNO (108 карт)'),
            selected: variant == 'uno',
            onSelected: (_) => onOptionChanged('unoVariant', 'uno'),
          ),
          ChoiceChip(
            label: const Text('101 (36 карт)'),
            selected: variant == '101',
            onSelected: (_) => onOptionChanged('unoVariant', '101'),
          ),
        ],
      ),
    );
  }
}
