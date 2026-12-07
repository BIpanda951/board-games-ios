import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Статичный высококонтрастный баннер ожидания переподключения (без анимаций).
class ReconnectBanner extends StatelessWidget {
  const ReconnectBanner({
    super.key,
    required this.isHost,
    required this.secondsLeft,
    required this.eInkMode,
  });

  final bool isHost;
  final int secondsLeft;
  final bool eInkMode;

  @override
  Widget build(BuildContext context) {
    final text = isHost
        ? 'Соперник отключился. Ожидание переподключения: $secondsLeft с'
        : 'Потеряна связь со столом. Переподключение ($secondsLeft с)...';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: eInkMode ? AppTheme.eInkDarkSquare : const Color(0xFFFFF3CD),
        border: Border(
          bottom: BorderSide(
            color: eInkMode
                ? AppTheme.eInkForeground
                : const Color(0xFFCC9A06),
            width: eInkMode ? 2 : 1,
          ),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.wifi_off,
            size: 20,
            color: eInkMode
                ? AppTheme.eInkForeground
                : const Color(0xFF664D03),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: eInkMode
                    ? AppTheme.eInkForeground
                    : const Color(0xFF664D03),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
