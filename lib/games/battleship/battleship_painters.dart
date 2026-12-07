import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'battleship_models.dart';

/// Векторный CustomPainter поля Морского боя 10×10 с координатами А-К и 1-10.
class BattleshipGridPainter extends CustomPainter {
  const BattleshipGridPainter({
    required this.marks,
    required this.ships,
    required this.eInkMode,
    this.lastShot,
  });

  final List<List<CellMark>> marks;
  final List<ShipPlacement> ships;
  final bool eInkMode;
  final GridCell? lastShot;

  static const List<String> colLetters = <String>[
    'А',
    'Б',
    'В',
    'Г',
    'Д',
    'Е',
    'Ж',
    'З',
    'И',
    'К',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // 11x11 сетка: 0-я строка/столбец под заголовки координат
    final cellSize = size.width / 11.0;

    final bgPaint = Paint()
      ..color = eInkMode ? AppTheme.eInkBackground : const Color(0xFFF4F9FC);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final gridPaint = Paint()
      ..color = eInkMode ? Colors.black : const Color(0xFF90A4AE)
      ..strokeWidth = eInkMode ? 1.5 : 1.0;

    final labelStyle = TextStyle(
      fontSize: cellSize * 0.48,
      fontWeight: FontWeight.w800,
      color: eInkMode ? Colors.black : const Color(0xFF263238),
    );

    for (var i = 0; i < 10; i++) {
      final colTp = TextPainter(
        text: TextSpan(text: colLetters[i], style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      colTp.paint(
        canvas,
        Offset(
          (i + 1) * cellSize + (cellSize - colTp.width) / 2,
          (cellSize - colTp.height) / 2,
        ),
      );

      final rowTp = TextPainter(
        text: TextSpan(text: '${i + 1}', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      rowTp.paint(
        canvas,
        Offset(
          (cellSize - rowTp.width) / 2,
          (i + 1) * cellSize + (cellSize - rowTp.height) / 2,
        ),
      );
    }

    // Корабли (собственные или уже потопленные вражеские)
    final shipFill = Paint()
      ..color = eInkMode ? AppTheme.eInkDarkSquare : const Color(0xFF546E7A);
    final shipBorder = Paint()
      ..color = eInkMode ? Colors.black : const Color(0xFF263238)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    for (final ship in ships) {
      final x = (ship.col + 1) * cellSize + 2;
      final y = (ship.row + 1) * cellSize + 2;
      final w = (ship.horizontal ? ship.length : 1) * cellSize - 4;
      final h = (ship.horizontal ? 1 : ship.length) * cellSize - 4;
      final rect = Rect.fromLTWH(x, y, w, h);
      canvas.drawRect(rect, shipFill);
      canvas.drawRect(rect, shipBorder);
    }

    // Линии сетки 10×10
    final origin = cellSize;
    final end = cellSize * 11;
    for (var i = 0; i <= 10; i++) {
      final pos = origin + i * cellSize;
      canvas.drawLine(Offset(pos, origin), Offset(pos, end), gridPaint);
      canvas.drawLine(Offset(origin, pos), Offset(end, pos), gridPaint);
    }

    // Отметки выстрелов
    for (var r = 0; r < 10; r++) {
      for (var c = 0; c < 10; c++) {
        final mark = marks[r][c];
        final rect = Rect.fromLTWH(
          (c + 1) * cellSize,
          (r + 1) * cellSize,
          cellSize,
          cellSize,
        );
        final center = rect.center;

        switch (mark) {
          case CellMark.unknown:
            break;
          case CellMark.miss:
            final dot = Paint()
              ..color = eInkMode ? Colors.black : const Color(0xFF37474F);
            canvas.drawCircle(center, cellSize * 0.16, dot);
          case CellMark.halo:
            final haloPaint = Paint()
              ..color = eInkMode ? Colors.black : const Color(0xFF78909C)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6;
            canvas.drawCircle(center, cellSize * 0.12, haloPaint);
          case CellMark.hit:
          case CellMark.sunk:
            final pad = cellSize * 0.22;
            final cross = Paint()
              ..color = eInkMode
                  ? Colors.black
                  : (mark == CellMark.sunk
                      ? const Color(0xFFB71C1C)
                      : const Color(0xFFE53935))
              ..strokeWidth = (cellSize * 0.11).clamp(2.0, 4.0)
              ..strokeCap = StrokeCap.round;
            canvas.drawLine(
              Offset(rect.left + pad, rect.top + pad),
              Offset(rect.right - pad, rect.bottom - pad),
              cross,
            );
            canvas.drawLine(
              Offset(rect.right - pad, rect.top + pad),
              Offset(rect.left + pad, rect.bottom - pad),
              cross,
            );
        }

        if (lastShot != null &&
            lastShot!.row == r &&
            lastShot!.col == c) {
          final hl = Paint()
            ..color = eInkMode ? Colors.black : const Color(0xFF0277BD)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5;
          canvas.drawRect(rect.deflate(1.5), hl);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant BattleshipGridPainter oldDelegate) => true;
}
