import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Универсальный контейнер руки карт:
/// - В цветном режиме: плавный веер с лёгким наклоном и перекрытием.
/// - В режиме E-Ink: ровная горизонтальная лента без наклона и без анимации.
class CardHandWidget extends StatelessWidget {
  const CardHandWidget({
    super.key,
    required this.itemCount,
    required this.cardWidth,
    required this.cardHeight,
    required this.eInkMode,
    required this.itemBuilder,
  });

  final int itemCount;
  final double cardWidth;
  final double cardHeight;
  final bool eInkMode;
  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (itemCount == 0) {
      return SizedBox(height: cardHeight + 12);
    }

    if (eInkMode) {
      return SizedBox(
        height: cardHeight + 14,
        child: Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List<Widget>.generate(itemCount, (i) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: itemBuilder(context, i),
                );
              }),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final idealStep = cardWidth * 0.72;
        final maxSpan = math.max(cardWidth, maxW - 16);
        final step = itemCount <= 1
            ? cardWidth
            : math.min(idealStep, (maxSpan - cardWidth) / (itemCount - 1));
        final totalWidth = cardWidth + (itemCount - 1) * math.max(24.0, step);

        if (totalWidth > maxW) {
          return SizedBox(
            height: cardHeight + 16,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: itemCount,
              itemBuilder: (ctx, i) => Padding(
                padding: const EdgeInsets.only(right: 4, top: 8),
                child: itemBuilder(ctx, i),
              ),
            ),
          );
        }

        final startX = (maxW - totalWidth) / 2;
        final mid = (itemCount - 1) / 2.0;

        return SizedBox(
          height: cardHeight + 22,
          width: maxW,
          child: Stack(
            clipBehavior: Clip.none,
            children: List<Widget>.generate(itemCount, (i) {
              final offset = i - mid;
              final angle = itemCount <= 2 ? 0.0 : offset * 0.032;
              final yArc = itemCount <= 2 ? 0.0 : (offset * offset) * 0.75;
              return AnimatedPositioned(
                duration: const Duration(milliseconds: 160),
                left: startX + i * math.max(24.0, step),
                top: 10 + yArc,
                child: Transform.rotate(
                  angle: angle,
                  alignment: Alignment.bottomCenter,
                  child: itemBuilder(context, i),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
