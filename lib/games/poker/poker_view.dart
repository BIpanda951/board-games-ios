import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'poker_models.dart';
import 'poker_painters.dart';

/// Адаптивный экран покера Техасский холдем Heads-Up 1 на 1.
class PokerView extends StatefulWidget {
  const PokerView({
    super.key,
    required this.snapshot,
    required this.eInkMode,
    required this.onAction,
  });

  final Map<String, dynamic> snapshot;
  final bool eInkMode;
  final void Function(Map<String, dynamic> action) onAction;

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
    final minRaise = (widget.snapshot['minBetOrRaise'] as int?) ?? 20;
    final maxRaise = (widget.snapshot['maxBetOrRaise'] as int?) ?? 20;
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 650;
        final cardWidth = compact
            ? math.min(54.0, (constraints.maxWidth - 72) / 5)
            : math.min(68.0, (constraints.maxWidth - 80) / 5);
        final cardHeight = cardWidth * 1.42;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(10),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, constraints.maxHeight - 20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                // Верх: Соперник
                _PlayerStatusStrip(
                  title: 'Соперник',
                  stack: oppStack,
                  streetBet: oppBet,
                  isDealer: !isDealer,
                  handTitle: oppHandTitle,
                  eInkMode: widget.eInkMode,
                  cards: oppCards ?? const <PlayingCard>[],
                  faceDownCount: oppCards == null ? 2 : 0,
                  cardWidth: cardWidth * 0.82,
                  cardHeight: cardHeight * 0.82,
                ),
                const SizedBox(height: 8),

                // Центр: Банк и общие карты стола
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: widget.eInkMode
                        ? AppTheme.eInkBackground
                        : const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: widget.eInkMode
                          ? AppTheme.eInkForeground
                          : const Color(0xFF2E7D32),
                      width: 2,
                    ),
                  ),
                  child: Column(
                    children: <Widget>[
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 4,
                        children: <Widget>[
                          Text(
                            'Раздача #$handNumber • $statusText',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            'Банк: $pot',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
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
                                ? SizedBox(
                                    width: cardWidth,
                                    height: cardHeight,
                                    child: CustomPaint(
                                      painter: PlayingCardPainter(
                                        card: boardCards[i],
                                        faceDown: false,
                                        eInkMode: widget.eInkMode,
                                      ),
                                    ),
                                  )
                                : Container(
                                    width: cardWidth,
                                    height: cardHeight,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: widget.eInkMode
                                            ? Colors.black
                                            : const Color(0xFF66BB6A),
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Низ: Игрок + кнопка Скрыть/показать карты
                _PlayerStatusStrip(
                  title: 'Вы',
                  stack: myStack,
                  streetBet: myBet,
                  isDealer: isDealer,
                  handTitle: myHandTitle,
                  eInkMode: widget.eInkMode,
                  cards: myCards,
                  faceDownCount: 0,
                  hideCards: _hideMyCards,
                  cardWidth: cardWidth * 0.92,
                  cardHeight: cardHeight * 0.92,
                  trailingAction: OutlinedButton(
                    onPressed: () => setState(() => _hideMyCards = !_hideMyCards),
                    child: Text(
                      _hideMyCards ? 'Показать карты' : 'Скрыть карты',
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Панель действий
                if (!isGameOver)
                  _buildControlsPanel(
                    street: street,
                    isMyTurn: isMyTurn,
                    canCheck: canCheck,
                    canRaise: canRaise,
                    toCall: toCall,
                    currentBet: currentBet,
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
    );
  }

  Widget _buildControlsPanel({
    required PokerStreet street,
    required bool isMyTurn,
    required bool canCheck,
    required bool canRaise,
    required int toCall,
    required int currentBet,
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
                child: const Text('Докупить фишки (1000)'),
              ),
            if (!needRebuy && oppNeedsRebuy)
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'У соперника 0 фишек. Ожидание докупки...',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            if (!needRebuy && !oppNeedsRebuy)
              FilledButton(
                onPressed: () =>
                    widget.onAction(const <String, dynamic>{'kind': 'next_hand'}),
                child: const Text('Следующая раздача'),
              ),
          ],
        ),
      );
    }

    if (!isMyTurn) {
      return Container(
        padding: const EdgeInsets.all(12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: widget.eInkMode ? Colors.black : AppTheme.standardBorder,
            width: widget.eInkMode ? 2 : 1,
          ),
        ),
        child: const Text(
          'Ожидание решения соперника...',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      );
    }

    final halfPotTarget = (currentBet + math.max(20, pot ~/ 2))
        .clamp(minRaise, maxRaise);
    final fullPotTarget = (currentBet + math.max(20, pot))
        .clamp(minRaise, maxRaise);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.eInkMode ? AppTheme.eInkBackground : Colors.white,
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
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () => widget.onAction(
                    <String, dynamic>{'kind': canCheck ? 'check' : 'call'},
                  ),
                  child: Text(canCheck ? 'Чек' : 'Колл $toCall'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: myStack > 0
                      ? () => widget.onAction(
                            const <String, dynamic>{'kind': 'all_in'},
                          )
                      : null,
                  child: Text('Олл-ин (${myBet + myStack})'),
                ),
              ),
            ],
          ),
          if (canRaise) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: <Widget>[
                OutlinedButton(
                  onPressed: () =>
                      setState(() => _sliderValue = minRaise.toDouble()),
                  child: Text('Мин ($minRaise)'),
                ),
                OutlinedButton(
                  onPressed: () =>
                      setState(() => _sliderValue = halfPotTarget.toDouble()),
                  child: Text('½ банка ($halfPotTarget)'),
                ),
                OutlinedButton(
                  onPressed: () =>
                      setState(() => _sliderValue = fullPotTarget.toDouble()),
                  child: Text('Банк ($fullPotTarget)'),
                ),
              ],
            ),
            if (maxRaise > minRaise)
              Slider(
                min: minRaise.toDouble(),
                max: maxRaise.toDouble(),
                value: effectiveSlider.toDouble(),
                onChanged: (v) => setState(() => _sliderValue = v),
              ),
            FilledButton(
              onPressed: () => widget.onAction(<String, dynamic>{
                'kind': currentBet == 0 ? 'bet' : 'raise',
                'amount': effectiveSlider,
              }),
              child: Text(
                currentBet == 0
                    ? 'Поставить $effectiveSlider'
                    : 'Рейз до $effectiveSlider',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlayerStatusStrip extends StatelessWidget {
  const _PlayerStatusStrip({
    required this.title,
    required this.stack,
    required this.streetBet,
    required this.isDealer,
    required this.handTitle,
    required this.eInkMode,
    required this.cards,
    required this.faceDownCount,
    required this.cardWidth,
    required this.cardHeight,
    this.hideCards = false,
    this.trailingAction,
  });

  final String title;
  final int stack;
  final int streetBet;
  final bool isDealer;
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
    final totalCardSlots = cards.isNotEmpty ? cards.length : faceDownCount;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: eInkMode ? AppTheme.eInkBackground : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: eInkMode ? AppTheme.eInkForeground : AppTheme.standardBorder,
          width: eInkMode ? 2 : 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    if (isDealer) ...<Widget>[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: eInkMode ? Colors.black : const Color(0xFF1F4E5F),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'D',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Стек: $stack • Ставка: $streetBet',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (handTitle != null && handTitle!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    handTitle!,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ],
                if (trailingAction != null) ...<Widget>[
                  const SizedBox(height: 6),
                  trailingAction!,
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(totalCardSlots, (i) {
              final card = i < cards.length ? cards[i] : null;
              return Padding(
                padding: const EdgeInsets.only(left: 4),
                child: SizedBox(
                  width: cardWidth,
                  height: cardHeight,
                  child: CustomPaint(
                    painter: PlayingCardPainter(
                      card: card,
                      faceDown: hideCards || card == null,
                      eInkMode: eInkMode,
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
