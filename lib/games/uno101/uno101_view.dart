import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/card_hand_widget.dart';
import '../../core/widgets/playing_card_widget.dart';
import '../../core/widgets/uno_card_widget.dart';
import 'uno101_models.dart';

/// Экран игр «UNO (108 карт)» и «101 (36 карт)» по компоновке «Дурак Онлайн».
class Uno101View extends StatelessWidget {
  const Uno101View({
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

  Future<void> _onUnoCardTap(
    BuildContext context,
    Map<String, dynamic> card,
    bool isMyTurn,
  ) async {
    if (!isMyTurn) {
      return;
    }
    final value = card['value'] as String;
    String? chosenColor;
    if (value == 'wild' || value == 'wild4') {
      chosenColor = await _pickUnoColor(context);
      if (chosenColor == null) {
        return;
      }
    }
    onAction(<String, dynamic>{
      'kind': 'play',
      'cardId': card['id'],
      'chosenColor': ?chosenColor,
    });
  }

  Future<String?> _pickUnoColor(BuildContext context) {
    const colors = <(String, String, Color)>[
      ('red', 'Красный (К)', Color(0xFFD32F2F)),
      ('blue', 'Синий (С)', Color(0xFF1976D2)),
      ('green', 'Зелёный (З)', Color(0xFF2E7D32)),
      ('yellow', 'Жёлтый (Ж)', Color(0xFFF9A825)),
    ];
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Выберите цвет'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: colors.map((c) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: eInkMode ? Colors.white : c.$3,
                  foregroundColor: eInkMode ? Colors.black : Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(c.$1),
                child: Text(c.$2),
              ),
            );
          }).toList(growable: false),
        ),
      ),
    );
  }

  Future<void> _on101CardTap(
    BuildContext context,
    Map<String, dynamic> card,
    bool isMyTurn,
  ) async {
    if (!isMyTurn) {
      return;
    }
    final rank = card['rank'] as int;
    String? chosenSuit;
    if (rank == 12) {
      chosenSuit = await _pick101Suit(context);
      if (chosenSuit == null) {
        return;
      }
    }
    onAction(<String, dynamic>{
      'kind': 'play',
      'rank': rank,
      'suit': card['suit'],
      'chosenSuit': ?chosenSuit,
    });
  }

  Future<String?> _pick101Suit(BuildContext context) {
    const suits = <(String, String)>[
      ('spades', 'Пики'),
      ('clubs', 'Трефы'),
      ('hearts', 'Черви'),
      ('diamonds', 'Бубны'),
    ];
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Заказать масть (Дама)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: suits.map((s) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(s.$1),
                child: Text(s.$2),
              ),
            );
          }).toList(growable: false),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final variant = Uno101Variant.fromWire(snapshot['variant'] as String?);
    final isUno = variant == Uno101Variant.uno;
    final statusText = (snapshot['statusText'] as String?) ?? '';
    final isMyTurn = snapshot['isMyTurn'] == true;
    final isGameOver = snapshot['isGameOver'] == true;
    final drawCount = (snapshot['drawPileCount'] as int?) ?? 0;
    final oppCount = (snapshot['opponentCardCount'] as int?) ?? 0;
    final myHand =
        (snapshot['myHand'] as List<dynamic>? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    final topCard = snapshot['topCard'] as Map<String, dynamic>;

    final tableBg =
        eInkMode ? AppTheme.eInkBackground : AppTheme.cardTableGreen;
    final onBg = eInkMode ? Colors.black : Colors.white;

    return Container(
      color: tableBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardW = math.min(66.0, (constraints.maxWidth - 48) / 6.0);
          final cardH = cardW * 1.44;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Column(
              children: <Widget>[
                // Верх: карты соперника (+ счёт для 101)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        isUno
                            ? '$opponentName ($oppCount карт)'
                            : '$opponentName ($oppCount карт) • Очки: ${snapshot['opponentScore'] ?? 0}',
                        style: TextStyle(
                          color: onBg,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List<Widget>.generate(
                        math.min(oppCount, 7),
                        (_) => Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: isUno
                              ? UnoCardWidget(
                                  width: 28,
                                  height: 40,
                                  colorWire: 'wild',
                                  symbol: '',
                                  eInkMode: eInkMode,
                                  faceDown: true,
                                )
                              : PlayingCardWidget(
                                  width: 28,
                                  height: 40,
                                  eInkMode: eInkMode,
                                  faceDown: true,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Центр: колода добора + открытая карта сброса + статус
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: eInkMode ? Colors.white : const Color(0xFF24573A),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            eInkMode ? Colors.black : const Color(0xFF478863),
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          isUno
                              ? '${variant.russianTitle} • $statusText'
                              : '${variant.russianTitle} (Вы: ${snapshot['myScore'] ?? 0} очк.) • $statusText',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: onBg,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                isUno
                                    ? UnoCardWidget(
                                        width: cardW,
                                        height: cardH,
                                        colorWire: 'wild',
                                        symbol: '',
                                        eInkMode: eInkMode,
                                        faceDown: true,
                                        onTap: isMyTurn && !isGameOver
                                            ? () => onAction(
                                                  const <String, dynamic>{
                                                    'kind': 'draw',
                                                  },
                                                )
                                            : null,
                                      )
                                    : PlayingCardWidget(
                                        width: cardW,
                                        height: cardH,
                                        eInkMode: eInkMode,
                                        faceDown: true,
                                        onTap: isMyTurn && !isGameOver
                                            ? () => onAction(
                                                  const <String, dynamic>{
                                                    'kind': 'draw',
                                                  },
                                                )
                                            : null,
                                      ),
                                const SizedBox(height: 4),
                                Text(
                                  'Колода: $drawCount',
                                  style: TextStyle(
                                    color: onBg,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 24),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                isUno
                                    ? UnoCardWidget(
                                        width: cardW,
                                        height: cardH,
                                        colorWire: topCard['color'] as String,
                                        symbol: topCard['symbol'] as String,
                                        eInkMode: eInkMode,
                                      )
                                    : PlayingCardWidget(
                                        width: cardW,
                                        height: cardH,
                                        eInkMode: eInkMode,
                                        rank: topCard['rank'] as int,
                                        suitWire: topCard['suit'] as String,
                                      ),
                                const SizedBox(height: 4),
                                Text(
                                  isUno
                                      ? 'Цвет: ${snapshot['activeColorTitle']}'
                                      : 'Масть: ${snapshot['activeSuitTitle']}',
                                  style: TextStyle(
                                    color: onBg,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Кнопки действия прямо над рукой
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    if (isMyTurn && !isGameOver)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: () =>
                            onAction(const <String, dynamic>{'kind': 'draw'}),
                        child: Text(
                          !isUno && ((snapshot['pendingDrawCount'] as int?) ?? 0) > 0
                              ? 'Взять +${snapshot['pendingDrawCount']}'
                              : 'Взять карту',
                        ),
                      ),
                    if (isUno &&
                        snapshot['pendingDrawnCardId'] != null &&
                        !isGameOver)
                      FilledButton(
                        onPressed: () =>
                            onAction(const <String, dynamic>{'kind': 'pass'}),
                        child: const Text('Пас'),
                      ),
                    if (!isUno && snapshot['canPass'] == true && !isGameOver)
                      FilledButton(
                        onPressed: () =>
                            onAction(const <String, dynamic>{'kind': 'pass'}),
                        child: const Text('Пас'),
                      ),
                    if (isUno && snapshot['canCallUno'] == true)
                      FilledButton(
                        onPressed: () => onAction(
                          const <String, dynamic>{'kind': 'call_uno'},
                        ),
                        child: const Text('UNO!'),
                      ),
                    if (isUno && snapshot['canCatchUno'] == true)
                      FilledButton(
                        onPressed: () => onAction(
                          const <String, dynamic>{'kind': 'catch_uno'},
                        ),
                        child: const Text('Поймать! (+2)'),
                      ),
                    if (!isUno && snapshot['roundOver'] == true && !isGameOver)
                      FilledButton(
                        onPressed: () => onAction(
                          const <String, dynamic>{'kind': 'next_round'},
                        ),
                        child: const Text('Следующий раунд'),
                      ),
                  ],
                ),
                const SizedBox(height: 4),

                // Рука игрока
                CardHandWidget(
                  itemCount: myHand.length,
                  cardWidth: cardW,
                  cardHeight: cardH,
                  eInkMode: eInkMode,
                  itemBuilder: (ctx, i) {
                    final card = myHand[i];
                    if (isUno) {
                      final isPending =
                          snapshot['pendingDrawnCardId'] == card['id'];
                      return UnoCardWidget(
                        width: cardW,
                        height: cardH,
                        colorWire: card['color'] as String,
                        symbol: card['symbol'] as String,
                        eInkMode: eInkMode,
                        highlighted: isPending,
                        onTap: () => _onUnoCardTap(context, card, isMyTurn),
                      );
                    }
                    return PlayingCardWidget(
                      width: cardW,
                      height: cardH,
                      eInkMode: eInkMode,
                      rank: card['rank'] as int,
                      suitWire: card['suit'] as String,
                      onTap: () => _on101CardTap(context, card, isMyTurn),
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
