import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'poker_models.dart';

/// Векторный CustomPainter игральной карты (в E-Ink: пики/трефы залиты, черви/бубны контурные).
class PlayingCardPainter extends CustomPainter {
  const PlayingCardPainter({
    required this.card,
    required this.faceDown,
    required this.eInkMode,
  });

  final PlayingCard? card;
  final bool faceDown;
  final bool eInkMode;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(1), const Radius.circular(8));

    final bgPaint = Paint()
      ..color = AppTheme.eInkBackground
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = eInkMode ? Colors.black : const Color(0xFF37474F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = eInkMode ? 2.0 : 1.5;

    canvas.drawRRect(rrect, bgPaint);

    if (faceDown || card == null) {
      final inner = RRect.fromRectAndRadius(
        rect.deflate(5),
        const Radius.circular(5),
      );
      canvas.save();
      canvas.clipRRect(inner);
      final patternPaint = Paint()
        ..color = eInkMode ? Colors.black : const Color(0xFF1F4E5F)
        ..strokeWidth = 1.6;
      for (var d = -size.height; d < size.width + size.height; d += 8) {
        canvas.drawLine(
          Offset(d, 0),
          Offset(d - size.height, size.height),
          patternPaint,
        );
        canvas.drawLine(
          Offset(d, 0),
          Offset(d + size.height, size.height),
          patternPaint,
        );
      }
      canvas.restore();
      canvas.drawRRect(inner, borderPaint);
      canvas.drawRRect(rrect, borderPaint);
      return;
    }

    canvas.drawRRect(rrect, borderPaint);

    final c = card!;
    final Color inkColor;
    final bool outlineOnly;
    if (eInkMode) {
      inkColor = Colors.black;
      outlineOnly = c.suit.isRed; // Черви и бубны — чёткие контурные!
    } else {
      inkColor = c.suit.isRed ? const Color(0xFFC62828) : const Color(0xFF111111);
      outlineOnly = false;
    }

    final rankSize = (size.width * 0.34).clamp(14.0, 26.0);
    final rankTp = TextPainter(
      text: TextSpan(
        text: c.rankLabel,
        style: TextStyle(
          color: inkColor,
          fontSize: rankSize,
          fontWeight: FontWeight.w900,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    rankTp.paint(canvas, const Offset(6, 5));

    // Малая масть в верхнем углу
    _drawSuit(
      canvas,
      c.suit,
      Offset(size.width - size.width * 0.22, 6 + size.width * 0.14),
      size.width * 0.24,
      inkColor,
      outlineOnly,
    );

    // Крупная масть в центре
    _drawSuit(
      canvas,
      c.suit,
      Offset(size.width / 2, size.height * 0.62),
      size.width * 0.48,
      inkColor,
      outlineOnly,
    );
  }

  void _drawSuit(
    Canvas canvas,
    CardSuit suit,
    Offset center,
    double size,
    Color color,
    bool outlineOnly,
  ) {
    final path = Path();
    final r = size / 2;

    switch (suit) {
      case CardSuit.hearts:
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

      case CardSuit.diamonds:
        path.moveTo(center.dx, center.dy - r * 0.95);
        path.lineTo(center.dx + r * 0.78, center.dy);
        path.lineTo(center.dx, center.dy + r * 0.95);
        path.lineTo(center.dx - r * 0.78, center.dy);
        path.close();

      case CardSuit.spades:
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

      case CardSuit.clubs:
        final cr = r * 0.38;
        final topCenter = Offset(center.dx, center.dy - r * 0.42);
        final leftCenter = Offset(center.dx - r * 0.44, center.dy + r * 0.10);
        final rightCenter = Offset(center.dx + r * 0.44, center.dy + r * 0.10);

        path.addOval(Rect.fromCircle(center: topCenter, radius: cr));
        path.addOval(Rect.fromCircle(center: leftCenter, radius: cr));
        path.addOval(Rect.fromCircle(center: rightCenter, radius: cr));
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
        ..strokeWidth = math.max(1.8, size * 0.09)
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
  bool shouldRepaint(covariant PlayingCardPainter oldDelegate) {
    return oldDelegate.card != card ||
        oldDelegate.faceDown != faceDown ||
        oldDelegate.eInkMode != eInkMode;
  }
}
