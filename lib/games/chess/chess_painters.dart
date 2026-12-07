import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'chess_models.dart';

/// Векторная отрисовка шахматной доски строго по эталону Lichess (и Square Chess для E-Ink).
class ChessBoardGridPainter extends CustomPainter {
  const ChessBoardGridPainter({
    required this.eInkMode,
    required this.flipped,
    this.selectedSquare,
    this.lastMoveFrom,
    this.lastMoveTo,
    this.checkSquare,
    this.legalTargets = const <BoardPos>{},
    this.occupiedSquares = const <BoardPos>{},
  });

  final bool eInkMode;
  final bool flipped;
  final BoardPos? selectedSquare;
  final BoardPos? lastMoveFrom;
  final BoardPos? lastMoveTo;
  final BoardPos? checkSquare;
  final Set<BoardPos> legalTargets;
  final Set<BoardPos> occupiedSquares;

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
        final pos = BoardPos(r, c);
        final rect = Rect.fromLTWH(vc * sqSize, vr * sqSize, sqSize, sqSize);
        final isDark = (r + c) % 2 == 1;

        canvas.drawRect(rect, isDark ? darkPaint : lightPaint);

        // В E-Ink: вместо серой заливки — диагональная чёрная штриховка на белом фоне.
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

        if (pos == lastMoveFrom || pos == lastMoveTo) {
          final lmPaint = Paint()
            ..color = eInkMode ? Colors.black : AppTheme.lichessLastMove
            ..style = eInkMode ? PaintingStyle.stroke : PaintingStyle.fill
            ..strokeWidth = 2.6;
          canvas.drawRect(
            eInkMode ? rect.deflate(2.0) : rect,
            lmPaint,
          );
        }

        if (pos == checkSquare) {
          final chkPaint = Paint()
            ..color = eInkMode ? Colors.black : const Color(0xCCDC3545)
            ..style = eInkMode ? PaintingStyle.stroke : PaintingStyle.fill
            ..strokeWidth = 3.5;
          canvas.drawRect(
            eInkMode ? rect.deflate(2.0) : rect,
            chkPaint,
          );
        }

        if (pos == selectedSquare) {
          final selPaint = Paint()
            ..color = eInkMode ? Colors.black : const Color(0xFF1B5E20)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2;
          canvas.drawRect(rect.deflate(1.6), selPaint);
        }

        if (legalTargets.contains(pos)) {
          final center = rect.center;
          if (occupiedSquares.contains(pos)) {
            final ringPaint = Paint()
              ..color = eInkMode ? Colors.black : AppTheme.lichessMoveDot
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.2;
            canvas.drawCircle(center, sqSize * 0.42, ringPaint);
          } else {
            final dotPaint = Paint()
              ..color = eInkMode ? Colors.black : AppTheme.lichessMoveDot;
            canvas.drawCircle(center, sqSize * 0.16, dotPaint);
          }
        }
      }
    }

    // Координаты внутри крайних клеток (как в Lichess)
    const files = <String>['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
    for (var i = 0; i < 8; i++) {
      final leftSquareIsDark = flipped ? ((7 - i) + 7) % 2 == 1 : (i + 0) % 2 == 1;
      final rankColor = eInkMode
          ? Colors.black
          : (leftSquareIsDark ? AppTheme.lichessLight : AppTheme.lichessDark);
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

      final bottomSquareIsDark =
          flipped ? (0 + (7 - i)) % 2 == 1 : (7 + i) % 2 == 1;
      final fileColor = eInkMode
          ? Colors.black
          : (bottomSquareIsDark ? AppTheme.lichessLight : AppTheme.lichessDark);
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
  bool shouldRepaint(covariant ChessBoardGridPainter oldDelegate) {
    return oldDelegate.eInkMode != eInkMode ||
        oldDelegate.flipped != flipped ||
        oldDelegate.selectedSquare != selectedSquare ||
        oldDelegate.lastMoveFrom != lastMoveFrom ||
        oldDelegate.lastMoveTo != lastMoveTo ||
        oldDelegate.checkSquare != checkSquare ||
        oldDelegate.legalTargets != legalTargets ||
        oldDelegate.occupiedSquares != occupiedSquares;
  }
}

/// Векторный CustomPainter шахматной фигуры (без системных шрифтов/эмодзи).
class ChessPiecePainter extends CustomPainter {
  const ChessPiecePainter({
    required this.piece,
    required this.eInkMode,
  });

  final ChessPiece piece;
  final bool eInkMode;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final cx = size.width / 2;
    final cy = size.height / 2;

    final isWhite = piece.color == ChessColor.white;
    final fillColor = isWhite ? const Color(0xFFFFFFFF) : const Color(0xFF111111);
    final outlineColor = isWhite ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    final innerDetailColor = isWhite ? const Color(0xFF000000) : const Color(0xFFFFFFFF);

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.055).clamp(1.4, 3.0)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final haloPaint = Paint()
      ..color = isWhite ? Colors.transparent : const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.10).clamp(2.4, 4.6)
      ..strokeJoin = StrokeJoin.round;
    final outerDarkHalo = Paint()
      ..color = isWhite ? Colors.transparent : const Color(0xFF000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.05).clamp(1.4, 2.6)
      ..strokeJoin = StrokeJoin.round;
    final detailPaint = Paint()
      ..color = innerDetailColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.045).clamp(1.2, 2.5)
      ..strokeCap = StrokeCap.round;

    final path = _buildPiecePath(piece.type, cx, cy, s);

    if (!isWhite) {
      // Белый ореол вокруг чёрной фигуры гарантирует идеальный контраст на штриховке E-Ink.
      canvas.drawPath(path, haloPaint);
    }
    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
    if (!isWhite) {
      canvas.drawPath(path, outerDarkHalo);
    }
    _drawPieceDetails(canvas, piece.type, cx, cy, s, detailPaint);
  }

  Path _buildPiecePath(ChessPieceType type, double cx, double cy, double s) {
    final path = Path();
    final baseY = cy + s * 0.36;
    final topY = cy - s * 0.36;

    switch (type) {
      case ChessPieceType.pawn:
        path.addOval(
          Rect.fromCircle(center: Offset(cx, cy - s * 0.18), radius: s * 0.13),
        );
        path.moveTo(cx - s * 0.10, cy - s * 0.05);
        path.lineTo(cx + s * 0.10, cy - s * 0.05);
        path.lineTo(cx + s * 0.16, cy + s * 0.22);
        path.lineTo(cx + s * 0.24, baseY);
        path.lineTo(cx - s * 0.24, baseY);
        path.lineTo(cx - s * 0.16, cy + s * 0.22);
        path.close();

      case ChessPieceType.rook:
        path.moveTo(cx - s * 0.22, topY);
        path.lineTo(cx - s * 0.12, topY);
        path.lineTo(cx - s * 0.12, topY + s * 0.09);
        path.lineTo(cx - s * 0.05, topY + s * 0.09);
        path.lineTo(cx - s * 0.05, topY);
        path.lineTo(cx + s * 0.05, topY);
        path.lineTo(cx + s * 0.05, topY + s * 0.09);
        path.lineTo(cx + s * 0.12, topY + s * 0.09);
        path.lineTo(cx + s * 0.12, topY);
        path.lineTo(cx + s * 0.22, topY);
        path.lineTo(cx + s * 0.22, topY + s * 0.16);
        path.lineTo(cx + s * 0.16, topY + s * 0.22);
        path.lineTo(cx + s * 0.18, baseY - s * 0.10);
        path.lineTo(cx + s * 0.26, baseY);
        path.lineTo(cx - s * 0.26, baseY);
        path.lineTo(cx - s * 0.18, baseY - s * 0.10);
        path.lineTo(cx - s * 0.16, topY + s * 0.22);
        path.lineTo(cx - s * 0.22, topY + s * 0.16);
        path.close();

      case ChessPieceType.knight:
        path.moveTo(cx - s * 0.24, baseY);
        path.lineTo(cx - s * 0.16, cy + s * 0.16);
        path.quadraticBezierTo(
          cx - s * 0.26,
          cy - s * 0.08,
          cx - s * 0.06,
          topY + s * 0.02,
        );
        path.lineTo(cx - s * 0.02, topY - s * 0.04);
        path.lineTo(cx + s * 0.08, topY + s * 0.03);
        path.lineTo(cx + s * 0.24, cy - s * 0.10);
        path.lineTo(cx + s * 0.18, cy + s * 0.02);
        path.lineTo(cx + s * 0.04, cy - s * 0.02);
        path.quadraticBezierTo(
          cx + s * 0.16,
          cy + s * 0.14,
          cx + s * 0.25,
          baseY,
        );
        path.close();

      case ChessPieceType.bishop:
        path.addOval(
          Rect.fromCircle(
            center: Offset(cx, topY + s * 0.05),
            radius: s * 0.055,
          ),
        );
        path.moveTo(cx, topY + s * 0.10);
        path.quadraticBezierTo(
          cx + s * 0.22,
          cy - s * 0.04,
          cx + s * 0.14,
          cy + s * 0.18,
        );
        path.lineTo(cx + s * 0.26, baseY);
        path.lineTo(cx - s * 0.26, baseY);
        path.lineTo(cx - s * 0.14, cy + s * 0.18);
        path.quadraticBezierTo(
          cx - s * 0.22,
          cy - s * 0.04,
          cx,
          topY + s * 0.10,
        );
        path.close();

      case ChessPieceType.queen:
        path.moveTo(cx - s * 0.24, baseY);
        path.lineTo(cx - s * 0.30, cy - s * 0.14);
        path.lineTo(cx - s * 0.14, cy + s * 0.04);
        path.lineTo(cx - s * 0.12, topY + s * 0.06);
        path.lineTo(cx - s * 0.04, cy + s * 0.04);
        path.lineTo(cx, topY);
        path.lineTo(cx + s * 0.04, cy + s * 0.04);
        path.lineTo(cx + s * 0.12, topY + s * 0.06);
        path.lineTo(cx + s * 0.14, cy + s * 0.04);
        path.lineTo(cx + s * 0.30, cy - s * 0.14);
        path.lineTo(cx + s * 0.24, baseY);
        path.close();

      case ChessPieceType.king:
        path.moveTo(cx - s * 0.25, baseY);
        path.lineTo(cx - s * 0.24, cy + s * 0.04);
        path.quadraticBezierTo(
          cx - s * 0.28,
          cy - s * 0.18,
          cx - s * 0.07,
          cy - s * 0.14,
        );
        path.lineTo(cx - s * 0.04, topY + s * 0.12);
        path.lineTo(cx + s * 0.04, topY + s * 0.12);
        path.lineTo(cx + s * 0.07, cy - s * 0.14);
        path.quadraticBezierTo(
          cx + s * 0.28,
          cy - s * 0.18,
          cx + s * 0.24,
          cy + s * 0.04,
        );
        path.lineTo(cx + s * 0.25, baseY);
        path.close();
    }
    return path;
  }

  void _drawPieceDetails(
    Canvas canvas,
    ChessPieceType type,
    double cx,
    double cy,
    double s,
    Paint detailPaint,
  ) {
    final baseY = cy + s * 0.36;
    final topY = cy - s * 0.36;
    canvas.drawLine(
      Offset(cx - s * 0.18, baseY - s * 0.08),
      Offset(cx + s * 0.18, baseY - s * 0.08),
      detailPaint,
    );

    switch (type) {
      case ChessPieceType.king:
        canvas.drawLine(
          Offset(cx, topY),
          Offset(cx, topY + s * 0.13),
          detailPaint,
        );
        canvas.drawLine(
          Offset(cx - s * 0.07, topY + s * 0.06),
          Offset(cx + s * 0.07, topY + s * 0.06),
          detailPaint,
        );
      case ChessPieceType.bishop:
        canvas.drawLine(
          Offset(cx - s * 0.05, cy - s * 0.07),
          Offset(cx + s * 0.06, cy + s * 0.04),
          detailPaint,
        );
      case ChessPieceType.knight:
        canvas.drawCircle(
          Offset(cx + s * 0.05, cy - s * 0.14),
          s * 0.025,
          detailPaint..style = PaintingStyle.fill,
        );
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant ChessPiecePainter oldDelegate) {
    return oldDelegate.piece.color != piece.color ||
        oldDelegate.piece.type != piece.type ||
        oldDelegate.eInkMode != eInkMode;
  }
}
