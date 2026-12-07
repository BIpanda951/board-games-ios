import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/room_info.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/eink_route.dart';
import '../../network/session/game_session_controller.dart';
import '../game_shell/game_screen.dart';

/// Экран поиска столов по mDNS/Bonjour + фолбэк ручного ввода IP:порт через 10 с.
class JoinLobbyScreen extends StatefulWidget {
  const JoinLobbyScreen({super.key});

  @override
  State<JoinLobbyScreen> createState() => _JoinLobbyScreenState();
}

class _JoinLobbyScreenState extends State<JoinLobbyScreen> {
  Timer? _fallbackTimer;
  bool _showManualFallback = false;
  bool _connecting = false;
  bool _navigatedToGame = false;
  late final GameSessionController _sessionRef;

  @override
  void initState() {
    super.initState();
    _sessionRef = context.read<GameSessionController>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _startScan();
    });
  }

  void _startScan() {
    _fallbackTimer?.cancel();
    setState(() {
      _showManualFallback = false;
    });
    _sessionRef.startDiscovery();
    _fallbackTimer = Timer(const Duration(seconds: 10), () {
      if (mounted && _sessionRef.discoveredRooms.isEmpty) {
        setState(() {
          _showManualFallback = true;
        });
      }
    });
  }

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

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    _sessionRef.stopDiscovery();
    super.dispose();
  }

  Future<void> _connectToRoom(RoomInfo room) async {
    if (_connecting) {
      return;
    }
    setState(() => _connecting = true);
    final playerName = context.read<SettingsController>().playerName;
    final ok = await _sessionRef.joinRoom(room: room, playerName: playerName);
    if (!mounted) {
      return;
    }
    setState(() => _connecting = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_sessionRef.errorNotice ?? 'Не удалось войти за стол'),
        ),
      );
    }
  }

  Future<void> _openManualAddressDialog() async {
    final hostController = TextEditingController();
    final portController = TextEditingController();
    final formResult = await showDialog<(String, int)?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Подключение по адресу'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: hostController,
              decoration: const InputDecoration(
                labelText: 'IP-адрес хоста',
                hintText: 'Например: 192.168.1.42',
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: portController,
              decoration: const InputDecoration(
                labelText: 'Порт',
                hintText: 'Указан внизу экрана хоста',
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: <Widget>[
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () {
              final ip = hostController.text.trim();
              final port = int.tryParse(portController.text.trim());
              if (ip.isEmpty || port == null || port <= 0 || port > 65535) {
                return;
              }
              Navigator.of(ctx).pop((ip, port));
            },
            child: const Text('Подключиться'),
          ),
        ],
      ),
    );
    hostController.dispose();
    portController.dispose();

    if (formResult == null || !mounted) {
      return;
    }

    setState(() => _connecting = true);
    final playerName = context.read<SettingsController>().playerName;
    final ok = await _sessionRef.joinByAddress(
      host: formResult.$1,
      port: formResult.$2,
      playerName: playerName,
    );
    if (!mounted) {
      return;
    }
    setState(() => _connecting = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_sessionRef.errorNotice ?? 'Не удалось подключиться'),
        ),
      );
    }
  }

  Future<void> _leave() async {
    await _sessionRef.leaveRoom();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<GameSessionController>();
    final eInk = context.watch<SettingsController>().eInkMode;

    if (session.phase == SessionPhase.joiningLobby) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            _leave();
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Ожидание начала игры'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: _leave,
            ),
          ),
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            'Вы подключены к столу: ${session.hostName}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Выбранная игра: ${session.selectedGame.russianTitle}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(session.selectedGame.russianDescription),
                          const SizedBox(height: 20),
                          const Text(
                            'Ожидайте, пока хост нажмёт «Начать игру».',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton(
                            onPressed: _leave,
                            child: const Text('Выйти из стола'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final rooms = session.discoveredRooms;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Найти стол'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Обновить поиск',
            icon: const Icon(Icons.refresh),
            onPressed: _startScan,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: eInk ? AppTheme.eInkBackground : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: eInk
                            ? AppTheme.eInkForeground
                            : AppTheme.standardBorder,
                        width: eInk ? 2 : 1,
                      ),
                    ),
                    child: Text(
                      _connecting
                          ? 'Подключение к столу...'
                          : (rooms.isEmpty
                              ? 'Поиск столов в локальной Wi-Fi сети...'
                              : 'Найдены столы (${rooms.length}). Нажмите для входа:'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: rooms.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(Icons.wifi_find, size: 48),
                                const SizedBox(height: 12),
                                const Text(
                                  'Пока столов не обнаружено.\nУбедитесь, что оба устройства в одной Wi-Fi сети.',
                                  textAlign: TextAlign.center,
                                ),
                                if (_showManualFallback) ...<Widget>[
                                  const SizedBox(height: 20),
                                  TextButton(
                                    onPressed: _openManualAddressDialog,
                                    child: const Text(
                                      'Не видит стол? Ввести адрес вручную',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: rooms.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final room = rooms[index];
                              return Card(
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  leading: const Icon(Icons.table_restaurant),
                                  title: Text(
                                    room.hostDeviceName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Игра: ${room.gameType.russianTitle}',
                                  ),
                                  trailing: FilledButton(
                                    onPressed: _connecting
                                        ? null
                                        : () => _connectToRoom(room),
                                    child: const Text('Войти'),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  if (rooms.isNotEmpty && _showManualFallback)
                    Align(
                      alignment: Alignment.center,
                      child: TextButton(
                        onPressed: _openManualAddressDialog,
                        child: const Text('Не видит стол? Ввести адрес вручную'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
