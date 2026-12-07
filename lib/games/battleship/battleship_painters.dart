import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'battleship_models.dart';

/// Векторный CustomPainter классического Морского боя 10×10 (лист в клетку).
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
    final cellSize = size.width / 11.0;

    final bgPaint = Paint()
      ..color = eInkMode ? AppTheme.eInkBackground : AppTheme.battleshipPaper;
    canvas.drawRect(Offset.zero & size, bgPaint);

    final gridPaint = Paint()
      ..color = eInkMode ? Colors.black : AppTheme.battleshipGridLine
      ..strokeWidth = eInkMode ? 1.2 : 1.0;

    // Тетрадная сетка на весь лист (до координат)
    for (var i = 0; i <= 11; i++) {
      final pos = i * cellSize;
      canvas.drawLine(Offset(pos, 0), Offset(pos, size.height), gridPaint);
      canvas.drawLine(Offset(0, pos), Offset(size.width, pos), gridPaint);
    }

    // Утолщённая рамка вокруг игрового поля 10×10
    final origin = cellSize;
    final end = cellSize * 11;
    final outerBorder = Paint()
      ..color = eInkMode ? Colors.black : const Color(0xFF37474F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawRect(Rect.fromLTRB(origin, origin, end, end), outerBorder);

    final labelStyle = TextStyle(
      fontSize: (cellSize * 0.46).clamp(8.0, 15.0),
      fontWeight: FontWeight.w800,
      color: eInkMode ? Colors.black : const Color(0xFF1A237E),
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

    // Корабли в стиле синей ручки (или плотной штриховки в E-Ink)
    final shipFill = Paint()
      ..color = eInkMode ? Colors.white : AppTheme.battleshipShipFill;
    final shipBorder = Paint()
      ..color = eInkMode ? Colors.black : AppTheme.battleshipShipStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    for (final ship in ships) {
      final x = (ship.col + 1) * cellSize + 1.5;
      final y = (ship.row + 1) * cellSize + 1.5;
      final w = (ship.horizontal ? ship.length : 1) * cellSize - 3.0;
      final h = (ship.horizontal ? 1 : ship.length) * cellSize - 3.0;
      final rect = Rect.fromLTWH(x, y, w, h);
      canvas.drawRect(rect, shipFill);
      if (eInkMode) {
        canvas.save();
        canvas.clipRect(rect);
        final hatch = Paint()
          ..color = Colors.black
          ..strokeWidth = 1.2;
        for (var d = -h; d < w + h; d += 5.5) {
          canvas.drawLine(
            Offset(rect.left + d, rect.top),
            Offset(rect.left + d - h, rect.bottom),
            hatch,
          );
        }
        canvas.restore();
      }
      canvas.drawRect(rect, shipBorder);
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
              ..color = eInkMode ? Colors.black : const Color(0xFF455A64);
            canvas.drawCircle(center, cellSize * 0.16, dot);
          case CellMark.halo:
            final haloPaint = Paint()
              ..color = eInkMode ? Colors.black : const Color(0xFF78909C);
            canvas.drawCircle(center, cellSize * 0.10, haloPaint);
          case CellMark.hit:
          case CellMark.sunk:
            final pad = cellSize * 0.20;
            final cross = Paint()
              ..color = eInkMode ? Colors.black : AppTheme.battleshipHitRed
              ..strokeWidth = (cellSize * 0.12).clamp(2.0, 3.8)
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
            ..color = eInkMode ? Colors.black : AppTheme.battleshipShipStroke
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0;
          canvas.drawRect(rect.deflate(1.5), hl);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant BattleshipGridPainter oldDelegate) => true;
}
