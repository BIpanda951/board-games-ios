import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'checkers_models.dart';

/// Векторная отрисовка доски для русских шашек строго по эталону Lidraughts / Lichess.
class CheckersBoardPainter extends CustomPainter {
  const CheckersBoardPainter({
    required this.eInkMode,
    required this.flipped,
    this.selectedSquare,
    this.lastFrom,
    this.lastTo,
    this.legalTargets = const <CheckerPos>{},
  });

  final bool eInkMode;
  final bool flipped;
  final CheckerPos? selectedSquare;
  final CheckerPos? lastFrom;
  final CheckerPos? lastTo;
  final Set<CheckerPos> legalTargets;

  @override
  void paint(Canvas canvas, Size size) {
    final sqSize = size.width / 8.0;
    final lightPaint = Paint()
      ..color = eInkMode ? AppTheme.eInkBackground : AppTheme.lichessLight;
    final darkPaint = Paint()
      ..color = eInkMode ? AppTheme.eInkBackground : AppTheme.lichessDark;
    final hatchPaint = Paint()
      ..color = Colors.black
      ..strokeWidth = 1.0;

    for (var vr = 0; vr < 8; vr++) {
      for (var vc = 0; vc < 8; vc++) {
        final r = flipped ? 7 - vr : vr;
        final c = flipped ? 7 - vc : vc;
        final pos = CheckerPos(r, c);
        final rect = Rect.fromLTWH(vc * sqSize, vr * sqSize, sqSize, sqSize);
        final isDark = pos.isDark;

        canvas.drawRect(rect, isDark ? darkPaint : lightPaint);

        if (eInkMode && isDark) {
          canvas.save();
          canvas.clipRect(rect);
          for (var offset = -sqSize; offset < sqSize * 2; offset += 6.5) {
            canvas.drawLine(
              Offset(rect.left + offset, rect.top),
              Offset(rect.left + offset - sqSize, rect.bottom),
              hatchPaint,
            );
          }
          canvas.restore();
        }

        if (pos == lastFrom || pos == lastTo) {
          final lmPaint = Paint()
            ..color = eInkMode ? Colors.black : AppTheme.lichessLastMove
            ..style = eInkMode ? PaintingStyle.stroke : PaintingStyle.fill
            ..strokeWidth = 2.6;
          canvas.drawRect(eInkMode ? rect.deflate(2.0) : rect, lmPaint);
        }

        if (pos == selectedSquare) {
          final selPaint = Paint()
            ..color = eInkMode ? Colors.black : const Color(0xFF1B5E20)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2;
          canvas.drawRect(rect.deflate(1.6), selPaint);
        }

        if (legalTargets.contains(pos)) {
          final dotPaint = Paint()
            ..color = eInkMode ? Colors.black : AppTheme.lichessMoveDot;
          canvas.drawCircle(rect.center, sqSize * 0.17, dotPaint);
        }
      }
    }

    // Координаты внутри крайних клеток
    const files = <String>['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
    for (var i = 0; i < 8; i++) {
      final leftIsDark = flipped ? ((7 - i) + 7) % 2 == 1 : (i + 0) % 2 == 1;
      final rankColor = eInkMode
          ? Colors.black
          : (leftIsDark ? AppTheme.lichessLight : AppTheme.lichessDark);
      final rankNum = flipped ? i + 1 : 8 - i;
      final rankTp = TextPainter(
        text: TextSpan(
          text: '$rankNum',
          style: TextStyle(
            fontSize: (sqSize * 0.21).clamp(9.0, 14.0),
            fontWeight: FontWeight.w800,
            color: rankColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      rankTp.paint(canvas, Offset(2, i * sqSize + 2));

      final bottomIsDark =
          flipped ? (0 + (7 - i)) % 2 == 1 : (7 + i) % 2 == 1;
      final fileColor = eInkMode
          ? Colors.black
          : (bottomIsDark ? AppTheme.lichessLight : AppTheme.lichessDark);
      final fileChar = files[flipped ? 7 - i : i];
      final fileTp = TextPainter(
        text: TextSpan(
          text: fileChar,
          style: TextStyle(
            fontSize: (sqSize * 0.21).clamp(9.0, 14.0),
            fontWeight: FontWeight.w800,
            color: fileColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      fileTp.paint(
        canvas,
        Offset(
          (i + 1) * sqSize - fileTp.width - 2,
          size.height - fileTp.height - 1,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CheckersBoardPainter oldDelegate) {
    return oldDelegate.eInkMode != eInkMode ||
        oldDelegate.flipped != flipped ||
        oldDelegate.selectedSquare != selectedSquare ||
        oldDelegate.lastFrom != lastFrom ||
        oldDelegate.lastTo != lastTo ||
        oldDelegate.legalTargets != legalTargets;
  }
}

/// Векторный CustomPainter шашки (обычной или дамки).
class CheckerPiecePainter extends CustomPainter {
  const CheckerPiecePainter({
    required this.piece,
    required this.eInkMode,
    this.isCapturedInChain = false,
  });

  final CheckerPiece piece;
  final bool eInkMode;
  final bool isCapturedInChain;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = s * 0.39;
    final isWhite = piece.color == CheckerColor.white;

    final fillPaint = Paint()
      ..color = isWhite
          ? const Color(0xFFFFFFFF)
          : (eInkMode ? const Color(0xFF111111) : const Color(0xFF222222))
      ..style = PaintingStyle.fill;

    final outerStroke = Paint()
      ..color = isWhite ? const Color(0xFF000000) : const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.055).clamp(1.6, 3.0);

    final whiteHalo = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.10).clamp(2.4, 4.4);

    final ringPaint = Paint()
      ..color = isWhite ? const Color(0xFF000000) : const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.038).clamp(1.2, 2.2);

    if (!isWhite) {
      canvas.drawCircle(center, radius, whiteHalo);
    }
    canvas.drawCircle(center, radius, fillPaint);
    canvas.drawCircle(center, radius, outerStroke);
    canvas.drawCircle(center, radius * 0.72, ringPaint);

    if (piece.isKing) {
      final crownPath = Path()
        ..moveTo(center.dx - radius * 0.44, center.dy + radius * 0.24)
        ..lineTo(center.dx - radius * 0.48, center.dy - radius * 0.16)
        ..lineTo(center.dx - radius * 0.18, center.dy + radius * 0.02)
        ..lineTo(center.dx, center.dy - radius * 0.30)
        ..lineTo(center.dx + radius * 0.18, center.dy + radius * 0.02)
        ..lineTo(center.dx + radius * 0.48, center.dy - radius * 0.16)
        ..lineTo(center.dx + radius * 0.44, center.dy + radius * 0.24)
        ..close();

      final crownPaint = Paint()
        ..color = isWhite ? const Color(0xFF000000) : const Color(0xFFFFFFFF)
        ..style = PaintingStyle.fill;
      canvas.drawPath(crownPath, crownPaint);
    }

    if (isCapturedInChain) {
      final crossPaint = Paint()
        ..color = isWhite ? Colors.black : Colors.white
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(center.dx - radius * 0.48, center.dy - radius * 0.48),
        Offset(center.dx + radius * 0.48, center.dy + radius * 0.48),
        crossPaint,
      );
      canvas.drawLine(
        Offset(center.dx + radius * 0.48, center.dy - radius * 0.48),
        Offset(center.dx - radius * 0.48, center.dy + radius * 0.48),
        crossPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CheckerPiecePainter oldDelegate) {
    return oldDelegate.piece.color != piece.color ||
        oldDelegate.piece.isKing != piece.isKing ||
        oldDelegate.eInkMode != eInkMode ||
        oldDelegate.isCapturedInChain != isCapturedInChain;
  }
}
