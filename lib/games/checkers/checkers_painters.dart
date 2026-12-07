import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'checkers_models.dart';

/// Векторная отрисовка доски для русских шашек (E-Ink штриховка #D0D0D0).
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
      ..color = eInkMode ? AppTheme.eInkBackground : const Color(0xFFF3E5C8);
    final darkPaint = Paint()
      ..color = eInkMode ? AppTheme.eInkDarkSquare : const Color(0xFF7D5A44);
    final hatchPaint = Paint()
      ..color = const Color(0xFFA8A8A8)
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
          for (var offset = -sqSize; offset < sqSize * 2; offset += 7.0) {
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
            ..color = eInkMode ? Colors.black : const Color(0x77FFD54F)
            ..style = eInkMode ? PaintingStyle.stroke : PaintingStyle.fill
            ..strokeWidth = 2.5;
          canvas.drawRect(eInkMode ? rect.deflate(2.5) : rect, lmPaint);
        }

        if (pos == selectedSquare) {
          final selPaint = Paint()
            ..color = eInkMode ? Colors.black : const Color(0xFF1B5E20)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5;
          canvas.drawRect(rect.deflate(2.0), selPaint);
        }

        if (legalTargets.contains(pos)) {
          final dotPaint = Paint()
            ..color = eInkMode ? Colors.black : const Color(0xCC2E7D32);
          canvas.drawCircle(rect.center, sqSize * 0.17, dotPaint);
        }
      }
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
      ..color = isWhite ? const Color(0xFFFFFFFF) : const Color(0xFF111111)
      ..style = PaintingStyle.fill;

    final outerStroke = Paint()
      ..color = isWhite ? const Color(0xFF000000) : const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.055).clamp(1.6, 3.0);

    final darkHalo = Paint()
      ..color = const Color(0xFF000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.08).clamp(2.2, 4.0);

    final ringPaint = Paint()
      ..color = isWhite ? const Color(0xFF000000) : const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.035).clamp(1.2, 2.2);

    if (!isWhite) {
      canvas.drawCircle(center, radius, darkHalo);
    }
    canvas.drawCircle(center, radius, fillPaint);
    canvas.drawCircle(center, radius, outerStroke);
    canvas.drawCircle(center, radius * 0.72, ringPaint);

    if (piece.isKing) {
      // Корона дамки
      final crownPath = Path()
        ..moveTo(center.dx - radius * 0.42, center.dy + radius * 0.22)
        ..lineTo(center.dx - radius * 0.46, center.dy - radius * 0.16)
        ..lineTo(center.dx - radius * 0.18, center.dy + radius * 0.02)
        ..lineTo(center.dx, center.dy - radius * 0.28)
        ..lineTo(center.dx + radius * 0.18, center.dy + radius * 0.02)
        ..lineTo(center.dx + radius * 0.46, center.dy - radius * 0.16)
        ..lineTo(center.dx + radius * 0.42, center.dy + radius * 0.22)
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
        Offset(center.dx - radius * 0.5, center.dy - radius * 0.5),
        Offset(center.dx + radius * 0.5, center.dy + radius * 0.5),
        crossPaint,
      );
      canvas.drawLine(
        Offset(center.dx + radius * 0.5, center.dy - radius * 0.5),
        Offset(center.dx - radius * 0.5, center.dy + radius * 0.5),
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
