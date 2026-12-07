import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/playing_card_widget.dart';
import 'poker_models.dart';

/// Экран Техасского холдема Heads-Up строго по компоновке классического Покер Онлайн:
/// сверху оппонент, в центре 5 общих карт + POT + D, снизу 2 карты игрока и панель ставок.
class PokerView extends StatefulWidget {
  const PokerView({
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
  State<PokerView> createState() => _PokerViewState();
}

class _PokerViewState extends State<PokerView> {
  bool _hideMyCards = false;
  double _sliderValue = 20;

  @override
  void didUpdateWidget(covariant PokerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final minVal = (widget.snapshot['minBetOrRaise'] as int?) ?? 20;
    final maxVal = (widget.snapshot['maxBetOrRaise'] as int?) ?? 20;
    if (_sliderValue < minVal || _sliderValue > maxVal) {
      _sliderValue = minVal.toDouble();
    }
  }

  List<PlayingCard> _parseCards(dynamic raw) {
    if (raw is! List<dynamic>) {
      return const <PlayingCard>[];
    }
    return raw
        .map((e) => PlayingCard.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final street = PokerStreet.fromWire(widget.snapshot['street'] as String?);
    final statusText = (widget.snapshot['statusText'] as String?) ?? '';
    final pot = (widget.snapshot['pot'] as int?) ?? 0;
    final currentBet = (widget.snapshot['currentBet'] as int?) ?? 0;
    final smallBlind = (widget.snapshot['smallBlind'] as int?) ?? 10;
    final bigBlind = (widget.snapshot['bigBlind'] as int?) ?? 20;
    final isDealer = widget.snapshot['isDealer'] == true;
    final isMyTurn = widget.snapshot['isMyTurn'] == true;
    final isGameOver = widget.snapshot['isGameOver'] == true;
    final myStack = (widget.snapshot['myStack'] as int?) ?? 0;
    final oppStack = (widget.snapshot['opponentStack'] as int?) ?? 0;
    final myBet = (widget.snapshot['myStreetBet'] as int?) ?? 0;
    final oppBet = (widget.snapshot['opponentStreetBet'] as int?) ?? 0;
    final toCall = (widget.snapshot['toCall'] as int?) ?? 0;
    final canCheck = widget.snapshot['canCheck'] == true;
    final canRaise = widget.snapshot['canRaise'] == true;
    final minRaise = (widget.snapshot['minBetOrRaise'] as int?) ?? bigBlind;
    final maxRaise = (widget.snapshot['maxBetOrRaise'] as int?) ?? bigBlind;
    final needRebuy = widget.snapshot['needRebuy'] == true;
    final oppNeedsRebuy = widget.snapshot['opponentNeedsRebuy'] == true;
    final handNumber = (widget.snapshot['handNumber'] as int?) ?? 1;

    final myCards = _parseCards(widget.snapshot['myHoleCards']);
    final oppCards = widget.snapshot['opponentHoleCards'] != null
        ? _parseCards(widget.snapshot['opponentHoleCards'])
        : null;
    final boardCards = _parseCards(widget.snapshot['communityCards']);

    final myHandTitle = widget.snapshot['myHandTitle'] as String?;
    final oppHandTitle = widget.snapshot['opponentHandTitle'] as String?;

    final effectiveSlider = _sliderValue
        .clamp(minRaise.toDouble(), math.max(minRaise, maxRaise).toDouble())
        .round();

    final tableBg =
        widget.eInkMode ? AppTheme.eInkBackground : AppTheme.pokerTableGreen;
    final onTableText = widget.eInkMode ? Colors.black : Colors.white;

    return Container(
      color: tableBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight < 680;
          final boardCardW = compact
              ? math.min(54.0, (constraints.maxWidth - 76) / 5)
              : math.min(68.0, (constraints.maxWidth - 88) / 5);
          final boardCardH = boardCardW * 1.42;

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(0, constraints.maxHeight - 16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Верх: аватар, имя и стек оппонента + карманные карты/рубашки
                  _PokerSeatBar(
                    name: widget.opponentName,
                    stack: oppStack,
                    streetBet: oppBet,
                    isDealer: !isDealer,
                    isTurn: !isMyTurn && street != PokerStreet.showdown && !isGameOver,
                    handTitle: oppHandTitle,
                    eInkMode: widget.eInkMode,
                    cards: oppCards ?? const <PlayingCard>[],
                    faceDownCount: oppCards == null ? 2 : 0,
                    cardWidth: boardCardW * 0.78,
                    cardHeight: boardCardH * 0.78,
                  ),
                  const SizedBox(height: 8),

                  // Центр: 5 общих карт, БАНК (POT) и статус улицы
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: widget.eInkMode
                          ? Colors.white
                          : const Color(0xFF174A31),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: widget.eInkMode
                            ? Colors.black
                            : const Color(0xFF3A7B59),
                        width: 2,
                      ),
                    ),
                    child: Column(
                      children: <Widget>[
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 4,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: widget.eInkMode
                                    ? Colors.black
                                    : const Color(0xFF0E3321),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'БАНК: $pot',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Text(
                              'Раздача #$handNumber • Блайнды $smallBlind/$bigBlind',
                              style: TextStyle(
                                color: onTableText,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List<Widget>.generate(5, (i) {
                            final hasCard = i < boardCards.length;
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: hasCard
                                  ? PlayingCardWidget(
                                      width: boardCardW,
                                      height: boardCardH,
                                      eInkMode: widget.eInkMode,
                                      rank: boardCards[i].rank,
                                      suitWire: boardCards[i].suit.wireName,
                                    )
                                  : Container(
                                      width: boardCardW,
                                      height: boardCardH,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(7),
                                        border: Border.all(
                                          color: widget.eInkMode
                                              ? Colors.black
                                              : const Color(0xFF438764),
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                            );
                          }),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          statusText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: onTableText,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Низ: 2 крупные карманные карты игрока, стек и кнопка «Скрыть/показать»
                  _PokerSeatBar(
                    name: widget.myName,
                    stack: myStack,
                    streetBet: myBet,
                    isDealer: isDealer,
                    isTurn: isMyTurn && !isGameOver,
                    handTitle: myHandTitle,
                    eInkMode: widget.eInkMode,
                    cards: myCards,
                    faceDownCount: 0,
                    hideCards: _hideMyCards,
                    cardWidth: boardCardW * 0.94,
                    cardHeight: boardCardH * 0.94,
                    trailingAction: OutlinedButton(
                      onPressed: () =>
                          setState(() => _hideMyCards = !_hideMyCards),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      child: Text(
                        _hideMyCards ? 'Показать' : 'Скрыть',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Нижняя полоса управления
                  if (!isGameOver)
                    _buildBottomControls(
                      street: street,
                      isMyTurn: isMyTurn,
                      canCheck: canCheck,
                      canRaise: canRaise,
                      toCall: toCall,
                      currentBet: currentBet,
                      bigBlind: bigBlind,
                      pot: pot,
                      myStack: myStack,
                      myBet: myBet,
                      minRaise: minRaise,
                      maxRaise: maxRaise,
                      effectiveSlider: effectiveSlider,
                      needRebuy: needRebuy,
                      oppNeedsRebuy: oppNeedsRebuy,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBottomControls({
    required PokerStreet street,
    required bool isMyTurn,
    required bool canCheck,
    required bool canRaise,
    required int toCall,
    required int currentBet,
    required int bigBlind,
    required int pot,
    required int myStack,
    required int myBet,
    required int minRaise,
    required int maxRaise,
    required int effectiveSlider,
    required bool needRebuy,
    required bool oppNeedsRebuy,
  }) {
    if (street == PokerStreet.showdown) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: widget.eInkMode ? Colors.black : AppTheme.standardBorder,
            width: widget.eInkMode ? 2 : 1,
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: <Widget>[
            if (needRebuy)
              FilledButton(
                onPressed: () =>
                    widget.onAction(const <String, dynamic>{'kind': 'rebuy'}),
                child: const Text('Докупить фишки'),
              ),
            if (!needRebuy && oppNeedsRebuy)
              const Padding(
                padding: EdgeInsets.all(6),
                child: Text(
                  'У соперника 0 фишек. Ожидание докупки...',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            if (!needRebuy && !oppNeedsRebuy)
              FilledButton(
                onPressed: () => widget.onAction(
                  const <String, dynamic>{'kind': 'next_hand'},
                ),
                child: const Text('Следующая раздача'),
              ),
          ],
        ),
      );
    }

    if (!isMyTurn) {
      return Container(
        padding: const EdgeInsets.all(10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: widget.eInkMode ? Colors.black : AppTheme.standardBorder,
            width: widget.eInkMode ? 2 : 1,
          ),
        ),
        child: const Text(
          'Ожидание хода соперника...',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      );
    }

    final halfPotTarget =
        (currentBet + math.max(bigBlind, pot ~/ 2)).clamp(minRaise, maxRaise);
    final fullPotTarget =
        (currentBet + math.max(bigBlind, pot)).clamp(minRaise, maxRaise);

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.eInkMode ? Colors.black : AppTheme.standardBorder,
          width: widget.eInkMode ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () =>
                      widget.onAction(const <String, dynamic>{'kind': 'fold'}),
                  child: const Text('Фолд'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: FilledButton(
                  onPressed: () => widget.onAction(
                    <String, dynamic>{'kind': canCheck ? 'check' : 'call'},
                  ),
                  child: Text(canCheck ? 'Чек' : 'Колл $toCall'),
                ),
              ),
              const SizedBox(width: 6),
              if (canRaise)
                Expanded(
                  child: FilledButton(
                    onPressed: () => widget.onAction(<String, dynamic>{
                      'kind': currentBet == 0 ? 'bet' : 'raise',
                      'amount': effectiveSlider,
                    }),
                    child: Text(
                      currentBet == 0
                          ? 'Бет $effectiveSlider'
                          : 'Рейз $effectiveSlider',
                    ),
                  ),
                ),
            ],
          ),
          if (canRaise) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                _PresetBtn(
                  label: '½',
                  onPressed: () =>
                      setState(() => _sliderValue = halfPotTarget.toDouble()),
                ),
                const SizedBox(width: 4),
                _PresetBtn(
                  label: 'Банк',
                  onPressed: () =>
                      setState(() => _sliderValue = fullPotTarget.toDouble()),
                ),
                const SizedBox(width: 4),
                _PresetBtn(
                  label: 'All-In',
                  onPressed: () =>
                      setState(() => _sliderValue = maxRaise.toDouble()),
                ),
                if (maxRaise > minRaise)
                  Expanded(
                    child: Slider(
                      min: minRaise.toDouble(),
                      max: maxRaise.toDouble(),
                      value: effectiveSlider.toDouble(),
                      onChanged: (v) => setState(() => _sliderValue = v),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PresetBtn extends StatelessWidget {
  const _PresetBtn({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        minimumSize: const Size(44, 34),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }
}

class _PokerSeatBar extends StatelessWidget {
  const _PokerSeatBar({
    required this.name,
    required this.stack,
    required this.streetBet,
    required this.isDealer,
    required this.isTurn,
    required this.handTitle,
    required this.eInkMode,
    required this.cards,
    required this.faceDownCount,
    required this.cardWidth,
    required this.cardHeight,
    this.hideCards = false,
    this.trailingAction,
  });

  final String name;
  final int stack;
  final int streetBet;
  final bool isDealer;
  final bool isTurn;
  final String? handTitle;
  final bool eInkMode;
  final List<PlayingCard> cards;
  final int faceDownCount;
  final double cardWidth;
  final double cardHeight;
  final bool hideCards;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    final totalSlots = cards.isNotEmpty ? cards.length : faceDownCount;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'И';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isTurn
              ? (eInkMode ? Colors.black : const Color(0xFFFFC107))
              : (eInkMode ? Colors.black : AppTheme.standardBorder),
          width: isTurn || eInkMode ? 2 : 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 16,
            backgroundColor: eInkMode ? Colors.black : AppTheme.pokerTableGreen,
            child: Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (isDealer) ...<Widget>[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'D',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  'Стек: $stack  •  Ставка: $streetBet',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                if (handTitle != null && handTitle!.isNotEmpty)
                  Text(
                    handTitle!,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                if (trailingAction != null) ...<Widget>[
                  const SizedBox(height: 4),
                  trailingAction!,
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(totalSlots, (i) {
              final card = i < cards.length ? cards[i] : null;
              return Padding(
                padding: const EdgeInsets.only(left: 4),
                child: PlayingCardWidget(
                  width: cardWidth,
                  height: cardHeight,
                  eInkMode: eInkMode,
                  rank: card?.rank,
                  suitWire: card?.suit.wireName,
                  faceDown: hideCards || card == null,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
