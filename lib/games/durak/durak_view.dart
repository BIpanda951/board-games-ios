import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/card_hand_widget.dart';
import '../../core/widgets/playing_card_widget.dart';
import 'durak_models.dart';

/// Экран игры «Дурак» строго по эталону «Дурак Онлайн» (R-Soft):
/// сверху карты соперника, колода с открытым козырем поперёк, центр для пар карт,
/// кнопки действия над рукой и веер/полоса карт игрока снизу.
class DurakView extends StatefulWidget {
  const DurakView({
    super.key,
    required this.snapshot,
    required this.eInkMode,
    required this.onAction,
    this.myName = 'Вы',
    this.opponentName = 'Соперник',
  });

  final Map<String, dynamic> snapshot;
  final bool eInkMode;
  final void Function(Map<String, dynamic> action) onAction;
  final String myName;
  final String opponentName;

  @override
  State<DurakView> createState() => _DurakViewState();
}

class _DurakViewState extends State<DurakView> {
  DurakCard? _selectedCard;

  @override
  void didUpdateWidget(covariant DurakView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot != widget.snapshot) {
      _selectedCard = null;
    }
  }

  void _handleHandTap(
    DurakCard card,
    bool isAttacker,
    bool isDefender,
    bool defenderTaking,
    DurakMode mode,
    List<DurakPair> table,
    bool isGameOver,
  ) {
    if (isGameOver) {
      return;
    }
    if (isAttacker) {
      widget.onAction(<String, dynamic>{
        'kind': 'attack',
        'rank': card.rank,
        'suit': card.suit,
      });
      return;
    }
    if (isDefender && !defenderTaking) {
      final undefendedIndices = <int>[];
      for (var i = 0; i < table.length; i++) {
        if (!table[i].isDefended) {
          undefendedIndices.add(i);
        }
      }
      final canTransfer = mode == DurakMode.transfer &&
          table.isNotEmpty &&
          table.every((p) => !p.isDefended) &&
          card.rank == table.first.attack.rank;

      // Если на столе ровно 1 неотбитая карта и перевод невозможен — сразу бьём её
      if (undefendedIndices.length == 1 && !canTransfer) {
        widget.onAction(<String, dynamic>{
          'kind': 'defend',
          'rank': card.rank,
          'suit': card.suit,
          'pairIndex': undefendedIndices.first,
        });
        return;
      }

      setState(() {
        _selectedCard = _selectedCard == card ? null : card;
      });
    }
  }

  void _handleTablePairTap(int pairIndex, DurakPair pair) {
    final sel = _selectedCard;
    if (sel == null || pair.isDefended) {
      return;
    }
    widget.onAction(<String, dynamic>{
      'kind': 'defend',
      'rank': sel.rank,
      'suit': sel.suit,
      'pairIndex': pairIndex,
    });
    setState(() => _selectedCard = null);
  }

  @override
  Widget build(BuildContext context) {
    final mode = DurakMode.fromWire(widget.snapshot['mode'] as String?);
    final trumpSuit = (widget.snapshot['trumpSuit'] as String?) ?? 'spades';
    final rawTrump = widget.snapshot['trumpCard'] as Map<String, dynamic>?;
    final trumpCard = rawTrump != null ? DurakCard.fromJson(rawTrump) : null;
    final deckCount = (widget.snapshot['deckCount'] as int?) ?? 0;
    final discardCount = (widget.snapshot['discardCount'] as int?) ?? 0;
    final isAttacker = widget.snapshot['isAttacker'] == true;
    final isDefender = widget.snapshot['isDefender'] == true;
    final defenderTaking = widget.snapshot['defenderTaking'] == true;
    final isGameOver = widget.snapshot['isGameOver'] == true;
    final statusText = (widget.snapshot['statusText'] as String?) ?? '';
    final canBito = widget.snapshot['canBito'] == true;
    final canTake = widget.snapshot['canTake'] == true;
    final canPassTake = widget.snapshot['canPassTake'] == true;
    final oppCount = (widget.snapshot['opponentCardCount'] as int?) ?? 0;

    final myHand = (widget.snapshot['myHand'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => DurakCard.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final table = (widget.snapshot['table'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => DurakPair.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);

    final canTransferSelected = _selectedCard != null &&
        mode == DurakMode.transfer &&
        isDefender &&
        !defenderTaking &&
        table.isNotEmpty &&
        table.every((p) => !p.isDefended) &&
        _selectedCard!.rank == table.first.attack.rank;

    final tableBg =
        widget.eInkMode ? AppTheme.eInkBackground : AppTheme.cardTableGreen;
    final onBgText = widget.eInkMode ? Colors.black : Colors.white;

    return Container(
      color: tableBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardW = math.min(64.0, (constraints.maxWidth - 48) / 6.2);
          final cardH = cardW * 1.42;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Column(
              children: <Widget>[
                // Верх: карты соперника (рубашки)
                Row(
                  children: <Widget>[
                    Text(
                      '${widget.opponentName} ($oppCount)',
                      style: TextStyle(
                        color: onBgText,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: List<Widget>.generate(
                            math.min(oppCount, 9),
                            (i) => Padding(
                              padding: const EdgeInsets.only(left: 2),
                              child: PlayingCardWidget(
                                width: 30,
                                height: 42,
                                eInkMode: widget.eInkMode,
                                faceDown: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Центр: колода с открытым козырем поперёк + зона выкладывания пар карт
                Expanded(
                  child: Row(
                    children: <Widget>[
                      // Левая сторона: колода и козырь
                      SizedBox(
                        width: cardW + 30,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            _DeckAndTrumpWidget(
                              deckCount: deckCount,
                              trumpCard: trumpCard,
                              trumpSuit: trumpSuit,
                              cardW: cardW * 0.85,
                              cardH: cardH * 0.85,
                              eInkMode: widget.eInkMode,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Колода: $deckCount\nОтбой: $discardCount',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: onBgText,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Центральная просторная зона пар карт
                      Expanded(
                        child: Container(
                          height: double.infinity,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: widget.eInkMode
                                ? Colors.white
                                : const Color(0xFF24573A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: widget.eInkMode
                                  ? Colors.black
                                  : const Color(0xFF478863),
                              width: 2,
                            ),
                          ),
                          child: Column(
                            children: <Widget>[
                              Text(
                                '${mode.russianTitle} • $statusText',
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: onBgText,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: table.isEmpty
                                    ? Center(
                                        child: Text(
                                          isAttacker
                                              ? 'Нажмите на карту в руке для хода'
                                              : 'Ожидание карты атаки',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: onBgText,
                                            fontSize: 13,
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Wrap(
                                          spacing: 10,
                                          runSpacing: 10,
                                          alignment: WrapAlignment.center,
                                          children: List<Widget>.generate(
                                            table.length,
                                            (i) => _DurakTablePairWidget(
                                              pair: table[i],
                                              cardW: cardW * 0.86,
                                              cardH: cardH * 0.86,
                                              eInkMode: widget.eInkMode,
                                              canClickToDefend:
                                                  _selectedCard != null &&
                                                      !table[i].isDefended,
                                              onTap: () =>
                                                  _handleTablePairTap(i, table[i]),
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // Кнопки действия прямо над рукой
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    if (canBito)
                      FilledButton(
                        onPressed: () => widget.onAction(
                          const <String, dynamic>{'kind': 'bito'},
                        ),
                        child: const Text('Бито'),
                      ),
                    if (canTake)
                      FilledButton(
                        onPressed: () => widget.onAction(
                          const <String, dynamic>{'kind': 'take'},
                        ),
                        child: const Text('Беру'),
                      ),
                    if (canPassTake)
                      FilledButton(
                        onPressed: () => widget.onAction(
                          const <String, dynamic>{'kind': 'finish_take'},
                        ),
                        child: const Text('Пас'),
                      ),
                    if (canTransferSelected)
                      FilledButton(
                        onPressed: () {
                          final sel = _selectedCard!;
                          widget.onAction(<String, dynamic>{
                            'kind': 'transfer',
                            'rank': sel.rank,
                            'suit': sel.suit,
                          });
                          setState(() => _selectedCard = null);
                        },
                        child: const Text('Перевести'),
                      ),
                  ],
                ),
                const SizedBox(height: 4),

                // Веер/полоса карт игрока снизу
                CardHandWidget(
                  itemCount: myHand.length,
                  cardWidth: cardW,
                  cardHeight: cardH,
                  eInkMode: widget.eInkMode,
                  itemBuilder: (ctx, i) {
                    final card = myHand[i];
                    return PlayingCardWidget(
                      width: cardW,
                      height: cardH,
                      eInkMode: widget.eInkMode,
                      rank: card.rank,
                      suitWire: card.suit,
                      selected: _selectedCard == card,
                      onTap: () => _handleHandTap(
                        card,
                        isAttacker,
                        isDefender,
                        defenderTaking,
                        mode,
                        table,
                        isGameOver,
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DeckAndTrumpWidget extends StatelessWidget {
  const _DeckAndTrumpWidget({
    required this.deckCount,
    required this.trumpCard,
    required this.trumpSuit,
    required this.cardW,
    required this.cardH,
    required this.eInkMode,
  });

  final int deckCount;
  final DurakCard? trumpCard;
  final String trumpSuit;
  final double cardW;
  final double cardH;
  final bool eInkMode;

  @override
  Widget build(BuildContext context) {
    if (deckCount == 0 || trumpCard == null) {
      return Container(
        width: cardW,
        height: cardH * 0.72,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.black, width: 2),
        ),
        child: CustomPaint(
          size: Size(cardW * 0.65, cardW * 0.65),
          painter: _TrumpSuitOnlyPainter(
            suit: trumpSuit,
            eInkMode: eInkMode,
          ),
        ),
      );
    }

    return SizedBox(
      width: cardW + 24,
      height: cardH + 8,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: <Widget>[
          if (deckCount > 1)
            Positioned(
              left: 20,
              child: Transform.rotate(
                angle: math.pi / 2,
                child: PlayingCardWidget(
                  width: cardW * 0.85,
                  height: cardH * 0.85,
                  eInkMode: eInkMode,
                  rank: trumpCard!.rank,
                  suitWire: trumpCard!.suit,
                ),
              ),
            )
          else
            PlayingCardWidget(
              width: cardW,
              height: cardH,
              eInkMode: eInkMode,
              rank: trumpCard!.rank,
              suitWire: trumpCard!.suit,
            ),
          if (deckCount > 1)
            PlayingCardWidget(
              width: cardW,
              height: cardH,
              eInkMode: eInkMode,
              faceDown: true,
            ),
        ],
      ),
    );
  }
}

class _TrumpSuitOnlyPainter extends CustomPainter {
  const _TrumpSuitOnlyPainter({required this.suit, required this.eInkMode});

  final String suit;
  final bool eInkMode;

  @override
  void paint(Canvas canvas, Size size) {
    final isRed = suit == 'hearts' || suit == 'diamonds';
    final color = eInkMode
        ? Colors.black
        : (isRed ? const Color(0xFFC62828) : Colors.black);
    PlayingCardFacePainter(
      rank: 14,
      suitWire: suit,
      faceDown: false,
      eInkMode: eInkMode,
    );
    // Рисуем масть через текст-код? Нет — используем наш векторный контур:
    final path = Path();
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.42;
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
    if (eInkMode && isRed) {
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    } else {
      canvas.drawPath(path, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _TrumpSuitOnlyPainter oldDelegate) =>
      oldDelegate.suit != suit || oldDelegate.eInkMode != eInkMode;
}

class _DurakTablePairWidget extends StatelessWidget {
  const _DurakTablePairWidget({
    required this.pair,
    required this.cardW,
    required this.cardH,
    required this.eInkMode,
    required this.canClickToDefend,
    required this.onTap,
  });

  final DurakPair pair;
  final double cardW;
  final double cardH;
  final bool eInkMode;
  final bool canClickToDefend;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: canClickToDefend ? onTap : null,
      child: SizedBox(
        width: cardW + 14,
        height: cardH + 14,
        child: Stack(
          children: <Widget>[
            PlayingCardWidget(
              width: cardW,
              height: cardH,
              eInkMode: eInkMode,
              rank: pair.attack.rank,
              suitWire: pair.attack.suit,
              highlighted: canClickToDefend,
            ),
            if (pair.defense != null)
              Positioned(
                left: 12,
                top: 12,
                child: PlayingCardWidget(
                  width: cardW,
                  height: cardH,
                  eInkMode: eInkMode,
                  rank: pair.defense!.rank,
                  suitWire: pair.defense!.suit,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
