import 'dart:math';

import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../game_engine.dart';
import 'uno101_models.dart';

/// Полный авторитетный движок официального UNO (108 карт, правила для 2 игроков).
class UnoEngine implements GameEngine {
  UnoEngine({Random? random}) : _random = random ?? Random() {
    reset();
  }

  final Random _random;

  final Map<PlayerRole, List<UnoCard>> _hands = <PlayerRole, List<UnoCard>>{
    PlayerRole.host: <UnoCard>[],
    PlayerRole.guest: <UnoCard>[],
  };

  List<UnoCard> _drawPile = <UnoCard>[];
  final List<UnoCard> _discardPile = <UnoCard>[];

  late UnoColor _activeColor;
  PlayerRole _turn = PlayerRole.host;
  PlayerRole _startingSide = PlayerRole.host;
  PlayerRole? _winner;
  bool _endedByResign = false;

  String? _pendingDrawnCardId;
  PlayerRole? _unoVulnerable;
  final Set<PlayerRole> _unoCalledSafe = <PlayerRole>{};

  @override
  GameType get gameType => GameType.uno101;

  @override
  bool get isGameOver => _winner != null;

  PlayerRole get turn => _turn;
  UnoColor get activeColor => _activeColor;
  UnoCard get topCard => _discardPile.last;
  int get drawPileCount => _drawPile.length;
  PlayerRole? get winner => _winner;
  PlayerRole? get unoVulnerable => _unoVulnerable;
  String? get pendingDrawnCardId => _pendingDrawnCardId;
  List<UnoCard> handOf(PlayerRole role) =>
      List<UnoCard>.unmodifiable(_hands[role]!);

  /// Собирает полную официальную колоду UNO из ровно 108 карт.
  static List<UnoCard> buildStandard108Deck() {
    final deck = <UnoCard>[];
    var seq = 0;
    const colors = <UnoColor>[
      UnoColor.red,
      UnoColor.blue,
      UnoColor.green,
      UnoColor.yellow,
    ];
    const twoCopyValues = <UnoValue>[
      UnoValue.one,
      UnoValue.two,
      UnoValue.three,
      UnoValue.four,
      UnoValue.five,
      UnoValue.six,
      UnoValue.seven,
      UnoValue.eight,
      UnoValue.nine,
      UnoValue.skip,
      UnoValue.reverse,
      UnoValue.drawTwo,
    ];

    for (final c in colors) {
      deck.add(UnoCard(id: 'u_${seq++}', color: c, value: UnoValue.zero));
      for (final v in twoCopyValues) {
        deck.add(UnoCard(id: 'u_${seq++}', color: c, value: v));
        deck.add(UnoCard(id: 'u_${seq++}', color: c, value: v));
      }
    }
    for (var i = 0; i < 4; i++) {
      deck.add(
        UnoCard(id: 'u_${seq++}', color: UnoColor.wild, value: UnoValue.wild),
      );
      deck.add(
        UnoCard(
          id: 'u_${seq++}',
          color: UnoColor.wild,
          value: UnoValue.wildDrawFour,
        ),
      );
    }
    assert(deck.length == 108);
    return deck;
  }

  @override
  void reset({bool swapSides = false}) {
    _startingSide = swapSides ? _startingSide.opposite : PlayerRole.host;
    _winner = null;
    _endedByResign = false;
    _pendingDrawnCardId = null;
    _unoVulnerable = null;
    _unoCalledSafe.clear();
    _discardPile.clear();

    _drawPile = buildStandard108Deck()..shuffle(_random);
    _hands[PlayerRole.host] = <UnoCard>[];
    _hands[PlayerRole.guest] = <UnoCard>[];

    for (var i = 0; i < 7; i++) {
      _hands[PlayerRole.host]!.add(_drawPile.removeLast());
      _hands[PlayerRole.guest]!.add(_drawPile.removeLast());
    }

    // Первая карта не может быть +4
    while (_drawPile.last.value == UnoValue.wildDrawFour) {
      _drawPile.insert(0, _drawPile.removeLast());
    }
    final first = _drawPile.removeLast();
    _discardPile.add(first);
    _activeColor =
        first.color == UnoColor.wild ? UnoColor.red : first.color;
    _turn = _startingSide;

    if (first.value == UnoValue.skip || first.value == UnoValue.reverse) {
      _turn = _turn.opposite;
    } else if (first.value == UnoValue.drawTwo) {
      _drawCards(_turn, 2);
      _turn = _turn.opposite;
    }
  }

  void setupCustomState({
    required List<UnoCard> hostHand,
    required List<UnoCard> guestHand,
    required UnoCard topDiscard,
    required UnoColor activeColor,
    required List<UnoCard> drawPile,
    PlayerRole turn = PlayerRole.host,
  }) {
    _hands[PlayerRole.host] = List<UnoCard>.from(hostHand);
    _hands[PlayerRole.guest] = List<UnoCard>.from(guestHand);
    _discardPile
      ..clear()
      ..add(topDiscard);
    _activeColor = activeColor;
    _drawPile = List<UnoCard>.from(drawPile);
    _turn = turn;
    _winner = null;
    _endedByResign = false;
    _pendingDrawnCardId = null;
    _unoVulnerable = null;
    _unoCalledSafe.clear();
  }

  @override
  void applyDrawAgreement() {
    if (!isGameOver) {
      _winner = null;
      _endedByResign = true;
    }
  }

  @override
  void applyResign(PlayerRole actor) {
    if (!isGameOver) {
      _winner = actor.opposite;
      _endedByResign = true;
    }
  }

  bool canPlayCard(UnoCard card) {
    if (card.value.isWild) {
      return true;
    }
    return card.color == _activeColor || card.value == topCard.value;
  }

  void _drawCards(PlayerRole target, int count) {
    for (var i = 0; i < count; i++) {
      if (_drawPile.isEmpty) {
        if (_discardPile.length <= 1) {
          break;
        }
        final top = _discardPile.removeLast();
        _drawPile.addAll(_discardPile);
        _discardPile
          ..clear()
          ..add(top);
        _drawPile.shuffle(_random);
      }
      _hands[target]!.add(_drawPile.removeLast());
    }
    if (_hands[target]!.length > 1) {
      _unoCalledSafe.remove(target);
      if (_unoVulnerable == target) {
        _unoVulnerable = null;
      }
    }
  }

  @override
  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action) {
    if (isGameOver || _endedByResign) {
      return const ActionResult.rejected('Партия уже завершена.');
    }

    final kind = action['kind'];
    if (kind == 'call_uno') {
      if (_hands[actor]!.length <= 2) {
        _unoCalledSafe.add(actor);
        if (_unoVulnerable == actor) {
          _unoVulnerable = null;
        }
        return const ActionResult.ok();
      }
      return const ActionResult.rejected(
        '«UNO!» можно нажать, когда осталось 1–2 карты.',
      );
    }

    if (kind == 'catch_uno') {
      final opp = actor.opposite;
      if (_unoVulnerable == opp && _hands[opp]!.length == 1) {
        _drawCards(opp, 2);
        _unoVulnerable = null;
        return const ActionResult.ok();
      }
      return const ActionResult.rejected('Соперник не нарушал правило UNO.');
    }

    if (actor != _turn) {
      return const ActionResult.rejected('Сейчас ход соперника.');
    }

    if (kind == 'draw') {
      if (_pendingDrawnCardId != null) {
        return const ActionResult.rejected(
          'Сыграйте взятую карту или нажмите «Пас».',
        );
      }
      _unoVulnerable = null;
      _drawCards(actor, 1);
      final drawn = _hands[actor]!.last;
      if (canPlayCard(drawn)) {
        _pendingDrawnCardId = drawn.id;
      } else {
        _turn = actor.opposite;
      }
      return const ActionResult.ok();
    }

    if (kind == 'pass') {
      if (_pendingDrawnCardId == null) {
        return const ActionResult.rejected('Сначала возьмите карту из колоды.');
      }
      _pendingDrawnCardId = null;
      _turn = actor.opposite;
      return const ActionResult.ok();
    }

    if (kind == 'play') {
      final cardId = action['cardId'] as String?;
      if (cardId == null) {
        return const ActionResult.rejected('Не указана карта.');
      }
      if (_pendingDrawnCardId != null && cardId != _pendingDrawnCardId) {
        return const ActionResult.rejected(
          'Можно сыграть только только что взятую карту или нажать «Пас».',
        );
      }
      final hand = _hands[actor]!;
      final idx = hand.indexWhere((c) => c.id == cardId);
      if (idx == -1) {
        return const ActionResult.rejected('Карта не найдена в руке.');
      }
      final card = hand[idx];
      if (!canPlayCard(card)) {
        return const ActionResult.rejected(
          'Эта карта не подходит по цвету или номиналу.',
        );
      }

      UnoColor nextColor;
      if (card.value.isWild) {
        final chosen = action['chosenColor'] as String?;
        if (chosen == null || chosen == 'wild') {
          return const ActionResult.rejected('Выберите цвет для дикой карты.');
        }
        nextColor = UnoColor.fromWire(chosen);
      } else {
        nextColor = card.color;
      }

      hand.removeAt(idx);
      _discardPile.add(card);
      _activeColor = nextColor;
      _pendingDrawnCardId = null;
      _unoVulnerable = null;

      if (hand.isEmpty) {
        _winner = actor;
        return const ActionResult.ok();
      }

      if (hand.length == 1) {
        if (!_unoCalledSafe.contains(actor)) {
          _unoVulnerable = actor;
        }
      } else {
        _unoCalledSafe.remove(actor);
      }

      // Применение эффекта карты (для 2 игроков Reverse = Skip!)
      switch (card.value) {
        case UnoValue.skip:
        case UnoValue.reverse:
          _turn = actor;
        case UnoValue.drawTwo:
          _drawCards(actor.opposite, 2);
          _turn = actor;
        case UnoValue.wildDrawFour:
          _drawCards(actor.opposite, 4);
          _turn = actor;
        default:
          _turn = actor.opposite;
      }
      return const ActionResult.ok();
    }

    return const ActionResult.rejected('Неизвестное действие.');
  }

  @override
  Map<String, dynamic> serializeForRole(PlayerRole viewer) {
    final opponent = viewer.opposite;
    final isMyTurn = !isGameOver && !_endedByResign && _turn == viewer;
    final canCallUno =
        !isGameOver && _hands[viewer]!.length <= 2 && !_unoCalledSafe.contains(viewer);
    final canCatchUno = !isGameOver &&
        _unoVulnerable == opponent &&
        _hands[opponent]!.length == 1;

    String statusText;
    if (_winner != null) {
      if (_endedByResign) {
        statusText = _winner == viewer
            ? 'Вы победили (соперник сдался)'
            : 'Вы сдались';
      } else {
        statusText =
            _winner == viewer ? 'Победа в UNO!' : 'Соперник выиграл UNO';
      }
    } else if (isMyTurn) {
      statusText = _pendingDrawnCardId != null
          ? 'Сыграйте взятую карту или нажмите «Пас»'
          : 'Ваш ход • Цвет: ${_activeColor.russianTitle}';
    } else {
      statusText = 'Ход соперника • Цвет: ${_activeColor.russianTitle}';
    }

    return <String, dynamic>{
      'variant': Uno101Variant.uno.wireName,
      'variantTitle': Uno101Variant.uno.russianTitle,
      'isMyTurn': isMyTurn,
      'isGameOver': isGameOver || _endedByResign,
      'statusText': statusText,
      'activeColor': _activeColor.wireName,
      'activeColorTitle': _activeColor.russianTitle,
      'topCard': topCard.toJson(),
      'drawPileCount': _drawPile.length,
      'discardCount': _discardPile.length,
      'pendingDrawnCardId': isMyTurn ? _pendingDrawnCardId : null,
      'canCallUno': canCallUno,
      'canCatchUno': canCatchUno,
      'myHand':
          _hands[viewer]!.map((c) => c.toJson()).toList(growable: false),
      'opponentCardCount': _hands[opponent]!.length,
    };
  }
}
