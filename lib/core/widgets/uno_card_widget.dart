import 'package:flutter/material.dart';

/// Векторная 2D-карта UNO (с уникальными паттернами рамок и буквой цвета в E-Ink).
class UnoCardWidget extends StatelessWidget {
  const UnoCardWidget({
    super.key,
    required this.width,
    required this.height,
    required this.colorWire,
    required this.symbol,
    required this.eInkMode,
    this.faceDown = false,
    this.highlighted = false,
    this.onTap,
  });

  final double width;
  final double height;
  final String colorWire; // red, blue, green, yellow, wild
  final String symbol; // 0..9, ⊘, ⇄, +2, W, +4
  final bool eInkMode;
  final bool faceDown;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final widget = SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _UnoCardPainter(
          colorWire: colorWire,
          symbol: symbol,
          eInkMode: eInkMode,
          faceDown: faceDown,
          highlighted: highlighted,
        ),
      ),
    );
    if (onTap == null) {
      return widget;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: widget,
    );
  }
}

class _UnoCardPainter extends CustomPainter {
  const _UnoCardPainter({
    required this.colorWire,
    required this.symbol,
    required this.eInkMode,
    required this.faceDown,
    required this.highlighted,
  });

  final String colorWire;
  final String symbol;
  final bool eInkMode;
  final bool faceDown;
  final bool highlighted;

  String get _eInkColorCode {
    switch (colorWire) {
      case 'red':
        return 'К';
      case 'blue':
        return 'С';
      case 'green':
        return 'З';
      case 'yellow':
        return 'Ж';
      default:
        return 'Д';
    }
  }

  Color get _cardFillColor {
    switch (colorWire) {
      case 'red':
        return const Color(0xFFD32F2F);
      case 'blue':
        return const Color(0xFF1976D2);
      case 'green':
        return const Color(0xFF2E7D32);
      case 'yellow':
        return const Color(0xFFF9A825);
      default:
        return const Color(0xFF212121);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1),
      const Radius.circular(7),
    );

    if (faceDown) {
      final fill = Paint()
        ..color = eInkMode ? Colors.white : const Color(0xFF1F2429);
      final stroke = Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawRRect(rrect, fill);
      canvas.drawRRect(rrect, stroke);
      final inner = RRect.fromRectAndRadius(
        rect.deflate(5),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        inner,
        Paint()
          ..color = eInkMode ? Colors.black : Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: 'UNO',
          style: TextStyle(
            color: eInkMode ? Colors.black : Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: (size.width * 0.26).clamp(10.0, 18.0),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2),
      );
      return;
    }

    if (eInkMode) {
      canvas.drawRRect(rrect, Paint()..color = Colors.white);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = highlighted ? 3.2 : 2.0,
      );

      // Уникальный паттерн рамки по цвету для E-Ink
      final patternPaint = Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      final innerRect = rect.deflate(5);
      switch (colorWire) {
        case 'red':
          // Сплошная двойная рамка
          canvas.drawRect(innerRect, patternPaint);
        case 'blue':
          // Угловые скобки
          const len = 8.0;
          canvas.drawLine(innerRect.topLeft, innerRect.topLeft + const Offset(len, 0), patternPaint);
          canvas.drawLine(innerRect.topLeft, innerRect.topLeft + const Offset(0, len), patternPaint);
          canvas.drawLine(innerRect.bottomRight, innerRect.bottomRight - const Offset(len, 0), patternPaint);
          canvas.drawLine(innerRect.bottomRight, innerRect.bottomRight - const Offset(0, len), patternPaint);
        case 'green':
          // Точки по углам
          final dot = Paint()..color = Colors.black;
          canvas.drawCircle(innerRect.topRight + const Offset(-2, 2), 2.5, dot);
          canvas.drawCircle(innerRect.bottomLeft + const Offset(2, -2), 2.5, dot);
        case 'yellow':
          // Штрих-линии сверху и снизу
          canvas.drawLine(
            Offset(innerRect.left + 8, innerRect.top),
            Offset(innerRect.right - 8, innerRect.top),
            patternPaint,
          );
          canvas.drawLine(
            Offset(innerRect.left + 8, innerRect.bottom),
            Offset(innerRect.right - 8, innerRect.bottom),
            patternPaint,
          );
        default:
          // Дикие: ромб по центру за символом
          final cx = size.width / 2;
          final cy = size.height / 2;
          final r = size.width * 0.30;
          final diamond = Path()
            ..moveTo(cx, cy - r)
            ..lineTo(cx + r, cy)
            ..lineTo(cx, cy + r)
            ..lineTo(cx - r, cy)
            ..close();
          canvas.drawPath(diamond, patternPaint);
      }

      // Буквенный код цвета в углу
      final cornerTp = TextPainter(
        text: TextSpan(
          text: _eInkColorCode,
          style: TextStyle(
            color: Colors.black,
            fontSize: (size.width * 0.24).clamp(10.0, 16.0),
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      cornerTp.paint(canvas, const Offset(6, 5));

      final symTp = TextPainter(
        text: TextSpan(
          text: symbol,
          style: TextStyle(
            color: Colors.black,
            fontSize: (size.width * 0.38).clamp(14.0, 28.0),
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      symTp.paint(
        canvas,
        Offset(
          (size.width - symTp.width) / 2,
          (size.height - symTp.height) / 2 + 3,
        ),
      );
      return;
    }

    // Цветной режим: яркая плоская карта UNO с белым овалом в центре
    canvas.drawRRect(rrect, Paint()..color = _cardFillColor);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = highlighted ? const Color(0xFFFFEB3B) : Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlighted ? 3.0 : 2.0,
    );

    final ovalRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width * 0.72,
      height: size.height * 0.52,
    );
    canvas.drawOval(ovalRect, Paint()..color = Colors.white);

    final cornerTp = TextPainter(
      text: TextSpan(
        text: symbol,
        style: TextStyle(
          color: Colors.white,
          fontSize: (size.width * 0.22).clamp(10.0, 15.0),
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    cornerTp.paint(canvas, const Offset(6, 5));

    final centerTp = TextPainter(
      text: TextSpan(
        text: symbol,
        style: TextStyle(
          color: _cardFillColor,
          fontSize: (size.width * 0.36).clamp(14.0, 26.0),
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    centerTp.paint(
      canvas,
      Offset(
        (size.width - centerTp.width) / 2,
        (size.height - centerTp.height) / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _UnoCardPainter oldDelegate) {
    return oldDelegate.colorWire != colorWire ||
        oldDelegate.symbol != symbol ||
        oldDelegate.eInkMode != eInkMode ||
        oldDelegate.faceDown != faceDown ||
        oldDelegate.highlighted != highlighted;
  }
}
