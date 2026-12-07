import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';

/// Экран настроек: имя устройства и переключатель режима E-Ink.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    _nameController = TextEditingController(text: settings.playerName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final eInk = settings.eInkMode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Настройки'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          'Имя устройства в сети',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _nameController,
                          maxLength: 24,
                          decoration: const InputDecoration(
                            labelText: 'Имя игрока / устройства',
                            hintText: 'Например: Книга Digma или iPad',
                          ),
                          onSubmitted: (value) {
                            settings.setPlayerName(value);
                          },
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            onPressed: () {
                              settings.setPlayerName(_nameController.text);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Имя устройства сохранено'),
                                ),
                              );
                            },
                            child: const Text('Сохранить имя'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    title: const Text(
                      'Режим электронной книги (E-Ink)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Чисто белый фон, контрастные чёрные контуры 2px, штриховка тёмных клеток, контурные черви/бубны и полное отключение анимаций.',
                      ),
                    ),
                    value: eInk,
                    onChanged: (value) => settings.setEInkMode(value),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: eInk
                        ? AppTheme.eInkBackground
                        : Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: eInk
                          ? AppTheme.eInkForeground
                          : AppTheme.standardBorder,
                      width: eInk ? 2 : 1,
                    ),
                  ),
                  child: const Text(
                    'Игра работает полностью автономно по локальной сети Wi-Fi без доступа к интернету.',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
