import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'munchkin_models.dart';

/// Компактная 2D-миниатюра карты Манчкина:
/// строго заголовок, иконка, тип (Дверь/Сокровище) и ключевые цифры без длинного текста.
class MunchkinCardThumbnail extends StatelessWidget {
  const MunchkinCardThumbnail({
    super.key,
    required this.card,
    required this.eInkMode,
    this.width = 96,
    this.height = 136,
    this.selected = false,
    this.highlightText,
    this.onTap,
  });

  final MunchkinCardDef card;
  final bool eInkMode;
  final double width;
  final double height;
  final bool selected;
  final String? highlightText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDoor = card.deck == MunchkinDeck.door;
    final bg = eInkMode
        ? Colors.white
        : (isDoor ? const Color(0xFFFFF8ED) : const Color(0xFFFFFCEB));
    final accent = eInkMode
        ? Colors.black
        : (isDoor ? const Color(0xFF794822) : const Color(0xFFB57C16));
    final borderColor = eInkMode
        ? Colors.black
        : (selected ? const Color(0xFF1E88E5) : accent);

    final metrics = _buildKeyNumberLabel(card);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(eInkMode ? 4 : 8),
          border: Border.all(
            color: borderColor,
            width: eInkMode ? (selected ? 3 : 2) : (selected ? 2.5 : 1.5),
          ),
          boxShadow: eInkMode
              ? null
              : <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withAlpha(38),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Верхний бейдж типа (Дверь / Сокровище)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: eInkMode ? Colors.white : accent.withAlpha(28),
                border: Border.all(
                  color: eInkMode ? Colors.black : accent,
                  width: 1,
                ),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                card.deck.ruLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: eInkMode ? Colors.black : accent,
                ),
              ),
            ),
            const SizedBox(height: 3),
            // Название карты (макс 2 строки)
            Text(
              card.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: width < 88 ? 10 : 11,
                height: 1.1,
                fontWeight: FontWeight.w800,
                color: eInkMode ? Colors.black : const Color(0xFF1F2937),
              ),
            ),
            // Векторная иконка
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: CustomPaint(
                  painter: _MunchkinIconPainter(
                    iconKey: card.iconKey,
                    inkColor: eInkMode ? Colors.black : accent,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            // Ключевые цифры (уровень, бонус, сокровища, цена)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              decoration: BoxDecoration(
                color: eInkMode ? Colors.white : accent.withAlpha(22),
                border: Border(
                  top: BorderSide(
                    color: eInkMode ? Colors.black : accent,
                    width: 1,
                  ),
                ),
              ),
              child: Text(
                highlightText ?? metrics,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: eInkMode ? Colors.black : const Color(0xFF1F2937),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _buildKeyNumberLabel(MunchkinCardDef c) {
    switch (c.kind) {
      case MunchkinCardKind.monster:
        return 'Ур.${c.level} • ${c.treasures}с.';
      case MunchkinCardKind.gear:
        final b = '+${c.bonus}';
        final g = c.gold > 0 ? '${c.gold}з' : '0з';
        return c.isBig ? '$b • Б • $g' : '$b • $g';
      case MunchkinCardKind.oneShot:
        return '+${c.bonus} • ${c.gold}з';
      case MunchkinCardKind.monsterEnhancer:
        final sign = c.bonus >= 0 ? '+${c.bonus}' : '${c.bonus}';
        return '$sign • ${c.treasures >= 0 ? '+${c.treasures}' : '${c.treasures}'}с.';
      case MunchkinCardKind.levelUp:
        return '+1 ур.';
      case MunchkinCardKind.specialTreasure:
        return c.gold > 0 ? '${c.gold} з.' : c.kind.ruLabel;
      default:
        return c.kind.ruLabel;
    }
  }
}

/// Действие, доступное из всплывающего окна описания карты Манчкина.
class MunchkinModalAction {
  const MunchkinModalAction({
    required this.label,
    required this.onPressed,
    this.isPrimary = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool isPrimary;
}

/// Чистое всплывающее окно с полным текстом эффекта, непотребства и действиями.
Future<void> showMunchkinCardModal({
  required BuildContext context,
  required MunchkinCardDef card,
  required bool eInkMode,
  List<MunchkinModalAction> actions = const <MunchkinModalAction>[],
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: eInkMode ? Colors.white : const Color(0xFFFFFBF2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(eInkMode ? 4 : 12),
          side: BorderSide(
            color: eInkMode ? Colors.black : const Color(0xFF794822),
            width: 2,
          ),
        ),
        titlePadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        title: Row(
          children: <Widget>[
            SizedBox(
              width: 34,
              height: 34,
              child: CustomPaint(
                painter: _MunchkinIconPainter(
                  iconKey: card.iconKey,
                  inkColor: eInkMode ? Colors.black : const Color(0xFF794822),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    card.name,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: eInkMode ? Colors.black : const Color(0xFF1F2937),
                    ),
                  ),
                  Text(
                    '${card.deck.ruLabel} • ${card.kind.ruLabel}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: eInkMode ? Colors.black : const Color(0xFF4B5563),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (card.shortSummary.isNotEmpty) ...<Widget>[
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: eInkMode ? Colors.white : const Color(0xFFF3EAD8),
                    border: Border.all(color: Colors.black, width: 1.5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    card.shortSummary,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: eInkMode ? Colors.black : const Color(0xFF1F2937),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                card.description,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  color: eInkMode ? Colors.black : const Color(0xFF1F2937),
                ),
              ),
              if (card.badStuffText.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: eInkMode ? Colors.white : const Color(0xFFFEE2E2),
                    border: Border.all(
                      color: eInkMode ? Colors.black : const Color(0xFFB91C1C),
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Непотребство: ${card.badStuffText}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: eInkMode ? Colors.black : const Color(0xFF991B1B),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: <Widget>[
          for (final a in actions)
            if (a.isPrimary)
              FilledButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  a.onPressed();
                },
                child: Text(a.label),
              )
            else
              OutlinedButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  a.onPressed();
                },
                child: Text(a.label),
              ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Закрыть'),
          ),
        ],
      );
    },
  );
}

class _MunchkinIconPainter extends CustomPainter {
  const _MunchkinIconPainter({
    required this.iconKey,
    required this.inkColor,
  });

  final String iconKey;
  final Color inkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    if (s <= 4) return;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final stroke = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.08).clamp(1.6, 3.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (iconKey.startsWith('monster')) {
      // Силуэт головы монстра с рожками/глазами
      final body = Rect.fromCenter(
          center: Offset(cx, cy + s * 0.04), width: s * 0.62, height: s * 0.56);
      canvas.drawRRect(
          RRect.fromRectAndRadius(body, Radius.circular(s * 0.18)), stroke);
      // Рожки
      canvas.drawLine(Offset(cx - s * 0.18, cy - s * 0.24),
          Offset(cx - s * 0.28, cy - s * 0.40), stroke);
      canvas.drawLine(Offset(cx + s * 0.18, cy - s * 0.24),
          Offset(cx + s * 0.28, cy - s * 0.40), stroke);
      // Злые глаза и клыки
      canvas.drawCircle(Offset(cx - s * 0.13, cy - s * 0.02), s * 0.05, stroke);
      canvas.drawCircle(Offset(cx + s * 0.13, cy - s * 0.02), s * 0.05, stroke);
      canvas.drawLine(Offset(cx - s * 0.16, cy + s * 0.18),
          Offset(cx + s * 0.16, cy + s * 0.18), stroke);
    } else if (iconKey.contains('sword') || iconKey.contains('axe') || iconKey.contains('warrior')) {
      // Меч
      canvas.drawLine(Offset(cx - s * 0.26, cy + s * 0.26),
          Offset(cx + s * 0.28, cy - s * 0.28), stroke);
      canvas.drawLine(Offset(cx - s * 0.24, cy + s * 0.04),
          Offset(cx - s * 0.04, cy + s * 0.24), stroke);
    } else if (iconKey.contains('shield')) {
      // Щит
      final p = Path()
        ..moveTo(cx - s * 0.28, cy - s * 0.28)
        ..lineTo(cx + s * 0.28, cy - s * 0.28)
        ..lineTo(cx + s * 0.24, cy + s * 0.05)
        ..lineTo(cx, cy + s * 0.34)
        ..lineTo(cx - s * 0.24, cy + s * 0.05)
        ..close();
      canvas.drawPath(p, stroke);
    } else if (iconKey.contains('head') || iconKey.contains('special_star')) {
      // Корона / шлем
      final p = Path()
        ..moveTo(cx - s * 0.30, cy + s * 0.22)
        ..lineTo(cx - s * 0.30, cy - s * 0.12)
        ..lineTo(cx - s * 0.12, cy + s * 0.04)
        ..lineTo(cx, cy - s * 0.26)
        ..lineTo(cx + s * 0.12, cy + s * 0.04)
        ..lineTo(cx + s * 0.30, cy - s * 0.12)
        ..lineTo(cx + s * 0.30, cy + s * 0.22)
        ..close();
      canvas.drawPath(p, stroke);
    } else if (iconKey.contains('potion')) {
      // Колба зелья
      canvas.drawRect(
          Rect.fromCenter(
              center: Offset(cx, cy - s * 0.26),
              width: s * 0.18,
              height: s * 0.12),
          stroke);
      canvas.drawCircle(Offset(cx, cy + s * 0.08), s * 0.26, stroke);
    } else if (iconKey.contains('curse')) {
      // Молния проклятия
      final p = Path()
        ..moveTo(cx + s * 0.08, cy - s * 0.34)
        ..lineTo(cx - s * 0.16, cy + s * 0.02)
        ..lineTo(cx + s * 0.04, cy + s * 0.02)
        ..lineTo(cx - s * 0.10, cy + s * 0.34);
      canvas.drawPath(p, stroke);
    } else if (iconKey.contains('level_up')) {
      // Стрелка вверх (+1)
      canvas.drawLine(
          Offset(cx, cy + s * 0.30), Offset(cx, cy - s * 0.28), stroke);
      canvas.drawLine(Offset(cx - s * 0.22, cy - s * 0.06),
          Offset(cx, cy - s * 0.28), stroke);
      canvas.drawLine(Offset(cx + s * 0.22, cy - s * 0.06),
          Offset(cx, cy - s * 0.28), stroke);
    } else if (iconKey.contains('boots')) {
      // Сапог
      final p = Path()
        ..moveTo(cx - s * 0.14, cy - s * 0.28)
        ..lineTo(cx + s * 0.06, cy - s * 0.28)
        ..lineTo(cx + s * 0.06, cy + s * 0.08)
        ..lineTo(cx + s * 0.28, cy + s * 0.08)
        ..lineTo(cx + s * 0.28, cy + s * 0.26)
        ..lineTo(cx - s * 0.14, cy + s * 0.26)
        ..close();
      canvas.drawPath(p, stroke);
    } else {
      // Кристалл / сокровище / раса / класс по умолчанию
      final p = Path()
        ..moveTo(cx, cy - s * 0.32)
        ..lineTo(cx + s * 0.28, cy)
        ..lineTo(cx, cy + s * 0.32)
        ..lineTo(cx - s * 0.28, cy)
        ..close();
      canvas.drawPath(p, stroke);
      canvas.drawCircle(Offset(cx, cy), s * 0.07, stroke);
    }
  }

  @override
  bool shouldRepaint(_MunchkinIconPainter oldDelegate) =>
      oldDelegate.iconKey != iconKey || oldDelegate.inkColor != inkColor;
}
