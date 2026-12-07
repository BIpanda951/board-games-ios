import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Универсальная векторная 2D-карта для Покера, Дурака и 101.
class PlayingCardWidget extends StatelessWidget {
  const PlayingCardWidget({
    super.key,
    required this.width,
    required this.height,
    required this.eInkMode,
    this.rank,
    this.suitWire,
    this.faceDown = false,
    this.selected = false,
    this.highlighted = false,
    this.onTap,
  });

  final double width;
  final double height;
  final bool eInkMode;
  final int? rank;
  final String? suitWire;
  final bool faceDown;
  final bool selected;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = AnimatedContainer(
      duration: eInkMode ? Duration.zero : const Duration(milliseconds: 120),
      transform: Matrix4.translationValues(0, selected ? -10 : 0, 0),
      width: width,
      height: height,
      child: CustomPaint(
        size: Size(width, height),
        painter: PlayingCardFacePainter(
          rank: rank,
          suitWire: suitWire,
          faceDown: faceDown,
          eInkMode: eInkMode,
          selected: selected,
          highlighted: highlighted,
        ),
      ),
    );

    if (onTap == null) {
      return child;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    );
  }
}

class PlayingCardFacePainter extends CustomPainter {
  const PlayingCardFacePainter({
    required this.rank,
    required this.suitWire,
    required this.faceDown,
    required this.eInkMode,
    this.selected = false,
    this.highlighted = false,
  });

  final int? rank;
  final String? suitWire;
  final bool faceDown;
  final bool eInkMode;
  final bool selected;
  final bool highlighted;

  String get _rankLabel {
    switch (rank) {
      case 14:
        return 'A';
      case 13:
        return 'K';
      case 12:
        return 'Q';
      case 11:
        return 'J';
      default:
        return '${rank ?? ''}';
    }
  }

  bool get _isRed => suitWire == 'hearts' || suitWire == 'diamonds';

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1),
      const Radius.circular(7),
    );

    final bgPaint = Paint()
      ..color = AppTheme.eInkBackground
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, bgPaint);

    final borderWidth = (selected || highlighted || eInkMode) ? 2.2 : 1.4;
    final borderColor = eInkMode
        ? Colors.black
        : (selected
            ? const Color(0xFFFFC107)
            : (highlighted
                ? const Color(0xFF1565C0)
                : const Color(0xFF263238)));
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;

    if (faceDown || rank == null || suitWire == null) {
      final inner = RRect.fromRectAndRadius(
        rect.deflate(4),
        const Radius.circular(4),
      );
      canvas.save();
      canvas.clipRRect(inner);
      final hatchPaint = Paint()
        ..color = eInkMode ? Colors.black : const Color(0xFF1B4D3E)
        ..strokeWidth = 1.4;
      for (var d = -size.height; d < size.width + size.height; d += 7) {
        canvas.drawLine(
          Offset(d, 0),
          Offset(d - size.height, size.height),
          hatchPaint,
        );
        canvas.drawLine(
          Offset(d, 0),
          Offset(d + size.height, size.height),
          hatchPaint,
        );
      }
      canvas.restore();
      canvas.drawRRect(inner, borderPaint);
      canvas.drawRRect(rrect, borderPaint);
      return;
    }

    canvas.drawRRect(rrect, borderPaint);

    final Color inkColor;
    final bool outlineOnly;
    if (eInkMode) {
      inkColor = Colors.black;
      outlineOnly = _isRed; // Черви/бубны — строго контурные в E-Ink
    } else {
      inkColor = _isRed ? const Color(0xFFC62828) : const Color(0xFF111111);
      outlineOnly = false;
    }

    final rankSize = (size.width * 0.31).clamp(12.0, 24.0);
    final rankTp = TextPainter(
      text: TextSpan(
        text: _rankLabel,
        style: TextStyle(
          color: inkColor,
          fontSize: rankSize,
          fontWeight: FontWeight.w900,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    rankTp.paint(canvas, const Offset(5, 4));

    final miniSuitSize = (size.width * 0.21).clamp(9.0, 16.0);
    _drawSuit(
      canvas,
      suitWire!,
      Offset(5 + rankTp.width / 2, 4 + rankTp.height + miniSuitSize * 0.55),
      miniSuitSize,
      inkColor,
      outlineOnly,
    );

    // Центральная крупная масть
    _drawSuit(
      canvas,
      suitWire!,
      Offset(size.width * 0.54, size.height * 0.60),
      (size.width * 0.44).clamp(16.0, 36.0),
      inkColor,
      outlineOnly,
    );
  }

  static void _drawSuit(
    Canvas canvas,
    String suit,
    Offset center,
    double size,
    Color color,
    bool outlineOnly,
  ) {
    final path = Path();
    final r = size / 2;

    switch (suit) {
      case 'hearts':
        path.moveTo(center.dx, center.dy + r * 0.9);
        path.cubicTo(
          center.dx - r * 1.25,
          center.dy + r * 0.1,
          center.dx - r * 0.85,
          center.dy - r * 1.0,
          center.dx,
          center.dy - r * 0.35,
        );
        path.cubicTo(
          center.dx + r * 0.85,
          center.dy - r * 1.0,
          center.dx + r * 1.25,
          center.dy + r * 0.1,
          center.dx,
          center.dy + r * 0.9,
        );
        path.close();

      case 'diamonds':
        path.moveTo(center.dx, center.dy - r * 0.95);
        path.lineTo(center.dx + r * 0.78, center.dy);
        path.lineTo(center.dx, center.dy + r * 0.95);
        path.lineTo(center.dx - r * 0.78, center.dy);
        path.close();

      case 'spades':
        path.moveTo(center.dx, center.dy - r * 0.95);
        path.cubicTo(
          center.dx + r * 1.2,
          center.dy - r * 0.05,
          center.dx + r * 0.95,
          center.dy + r * 0.75,
          center.dx + r * 0.16,
          center.dy + r * 0.38,
        );
        path.lineTo(center.dx + r * 0.32, center.dy + r * 0.92);
        path.lineTo(center.dx - r * 0.32, center.dy + r * 0.92);
        path.lineTo(center.dx - r * 0.16, center.dy + r * 0.38);
        path.cubicTo(
          center.dx - r * 0.95,
          center.dy + r * 0.75,
          center.dx - r * 1.2,
          center.dy - r * 0.05,
          center.dx,
          center.dy - r * 0.95,
        );
        path.close();

      case 'clubs':
      default:
        final cr = r * 0.38;
        path.addOval(
          Rect.fromCircle(
            center: Offset(center.dx, center.dy - r * 0.42),
            radius: cr,
          ),
        );
        path.addOval(
          Rect.fromCircle(
            center: Offset(center.dx - r * 0.44, center.dy + r * 0.10),
            radius: cr,
          ),
        );
        path.addOval(
          Rect.fromCircle(
            center: Offset(center.dx + r * 0.44, center.dy + r * 0.10),
            radius: cr,
          ),
        );
        path.moveTo(center.dx - r * 0.14, center.dy + r * 0.15);
        path.lineTo(center.dx + r * 0.14, center.dy + r * 0.15);
        path.lineTo(center.dx + r * 0.30, center.dy + r * 0.92);
        path.lineTo(center.dx - r * 0.30, center.dy + r * 0.92);
        path.close();
    }

    if (outlineOnly) {
      final fillWhite = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      final strokePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.6, size * 0.09)
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, fillWhite);
      canvas.drawPath(path, strokePaint);
    } else {
      final fillPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, fillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant PlayingCardFacePainter oldDelegate) {
    return oldDelegate.rank != rank ||
        oldDelegate.suitWire != suitWire ||
        oldDelegate.faceDown != faceDown ||
        oldDelegate.eInkMode != eInkMode ||
        oldDelegate.selected != selected ||
        oldDelegate.highlighted != highlighted;
  }
}
