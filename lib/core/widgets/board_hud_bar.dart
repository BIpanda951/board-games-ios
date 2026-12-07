import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Тонкая информационная строка игрока над/под доской в стиле Lichess.
class BoardPlayerStrip extends StatelessWidget {
  const BoardPlayerStrip({
    super.key,
    required this.name,
    required this.isTurn,
    required this.eInkMode,
    this.statusBadge,
    this.trailing,
  });

  final String name;
  final bool isTurn;
  final bool eInkMode;
  final String? statusBadge;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final borderColor = eInkMode ? Colors.black : AppTheme.standardBorder;
    final bgColor = eInkMode
        ? AppTheme.eInkBackground
        : (isTurn ? const Color(0xFFFFFFFF) : const Color(0xFFECEAE3));

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border.all(
          color: isTurn
              ? (eInkMode ? Colors.black : AppTheme.standardPrimary)
              : borderColor,
          width: isTurn ? 2 : (eInkMode ? 2 : 1),
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isTurn
                  ? (eInkMode ? Colors.black : const Color(0xFF2E7D32))
                  : Colors.transparent,
              border: Border.all(
                color: eInkMode ? Colors.black : const Color(0xFF757575),
                width: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isTurn ? FontWeight.w800 : FontWeight.w600,
                color: Colors.black,
              ),
            ),
          ),
          if (statusBadge != null && statusBadge!.isNotEmpty) ...<Widget>[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: eInkMode ? Colors.black : const Color(0xFF37474F),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                statusBadge!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Компактный ряд иконок управления под доской (стиль Lichess).
class BoardActionIconBar extends StatelessWidget {
  const BoardActionIconBar({
    super.key,
    required this.eInkMode,
    required this.isGameOver,
    required this.supportsDrawOffer,
    this.onResign,
    this.onOfferDraw,
    this.onFlipBoard,
    this.onOpenMenu,
  });

  final bool eInkMode;
  final bool isGameOver;
  final bool supportsDrawOffer;
  final VoidCallback? onResign;
  final VoidCallback? onOfferDraw;
  final VoidCallback? onFlipBoard;
  final VoidCallback? onOpenMenu;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: eInkMode ? Colors.white : const Color(0xFFFFFFFF),
        border: Border.all(
          color: eInkMode ? Colors.black : AppTheme.standardBorder,
          width: eInkMode ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          if (!isGameOver && onResign != null)
            IconButton(
              tooltip: 'Сдаться',
              icon: const Icon(Icons.flag_outlined, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: onResign,
            ),
          if (!isGameOver && supportsDrawOffer && onOfferDraw != null)
            IconButton(
              tooltip: 'Предложить ничью',
              icon: const Icon(Icons.handshake_outlined, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: onOfferDraw,
            ),
          if (onFlipBoard != null)
            IconButton(
              tooltip: 'Перевернуть доску',
              icon: const Icon(Icons.swap_vert, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: onFlipBoard,
            ),
          if (onOpenMenu != null)
            IconButton(
              tooltip: 'Меню / Настройки',
              icon: const Icon(Icons.tune, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: onOpenMenu,
            ),
        ],
      ),
    );
  }
}
