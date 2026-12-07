import 'dart:math';

import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../game_engine.dart';
import 'uno101_models.dart';

/// Полный авторитетный движок классической карточной игры «101» (колода 36 карт).
class OneHundredOneEngine implements GameEngine {
  OneHundredOneEngine({Random? random}) : _random = random ?? Random() {
    reset();
  }

  static const List<String> suits = <String>[
    'spades',
    'clubs',
    'hearts',
    'diamonds',
  ];

  final Random _random;

  final Map<PlayerRole, List<Card101>> _hands = <PlayerRole, List<Card101>>{
    PlayerRole.host: <Card101>[],
    PlayerRole.guest: <Card101>[],
  };
  final Map<PlayerRole, int> _scores = <PlayerRole, int>{
    PlayerRole.host: 0,
    PlayerRole.guest: 0,
  };

  List<Card101> _drawPile = <Card101>[];
  final List<Card101> _discardPile = <Card101>[];

  late String _activeSuit;
  PlayerRole _turn = PlayerRole.host;
  PlayerRole _startingSide = PlayerRole.host;

  int _pendingDrawCount = 0;
  bool _mustCoverSix = false;
  bool _drewThisTurn = false;
  bool _roundOver = false;
  PlayerRole? _roundWinner;
  PlayerRole? _matchWinner;
  bool _endedByResign = false;
  int _roundNumber = 0;
  String _roundSummary = '';

  @override
  GameType get gameType => GameType.uno101;

  @override
  bool get isGameOver => _matchWinner != null || _endedByResign;

  PlayerRole get turn => _turn;
  String get activeSuit => _activeSuit;
  Card101 get topCard => _discardPile.last;
  int get pendingDrawCount => _pendingDrawCount;
  bool get mustCoverSix => _mustCoverSix;
  bool get roundOver => _roundOver;
  int scoreOf(PlayerRole role) => _scores[role] ?? 0;
  List<Card101> handOf(PlayerRole role) =>
      List<Card101>.unmodifiable(_hands[role]!);

  static List<Card101> build36Deck() {
    final deck = <Card101>[];
    for (final s in suits) {
      for (var r = 6; r <= 14; r++) {
        deck.add(Card101(r, s));
      }
    }
    return deck;
  }

  @override
  void reset({bool swapSides = false}) {
    _startingSide = swapSides ? _startingSide.opposite : PlayerRole.host;
    _scores[PlayerRole.host] = 0;
    _scores[PlayerRole.guest] = 0;
    _matchWinner = null;
    _endedByResign = false;
    _roundNumber = 0;
    _startNewRound(starter: _startingSide);
  }

  void setupCustomState({
    required List<Card101> hostHand,
    required List<Card101> guestHand,
    required Card101 topDiscard,
    required String activeSuit,
    required List<Card101> drawPile,
    PlayerRole turn = PlayerRole.host,
    int hostScore = 0,
    int guestScore = 0,
    int pendingDrawCount = 0,
    bool mustCoverSix = false,
  }) {
    _hands[PlayerRole.host] = List<Card101>.from(hostHand);
    _hands[PlayerRole.guest] = List<Card101>.from(guestHand);
    _discardPile
      ..clear()
      ..add(topDiscard);
    _activeSuit = activeSuit;
    _drawPile = List<Card101>.from(drawPile);
    _turn = turn;
    _scores[PlayerRole.host] = hostScore;
    _scores[PlayerRole.guest] = guestScore;
    _pendingDrawCount = pendingDrawCount;
    _mustCoverSix = mustCoverSix;
    _drewThisTurn = false;
    _roundOver = false;
    _roundWinner = null;
    _matchWinner = null;
    _endedByResign = false;
    _roundNumber = 1;
    _roundSummary = '';
  }

  void _startNewRound({required PlayerRole starter}) {
    _roundNumber += 1;
    _roundOver = false;
    _roundWinner = null;
    _roundSummary = '';
    _pendingDrawCount = 0;
    _mustCoverSix = false;
    _drewThisTurn = false;
    _discardPile.clear();

    _drawPile = build36Deck()..shuffle(_random);
    _hands[PlayerRole.host] = <Card101>[];
    _hands[PlayerRole.guest] = <Card101>[];
    for (var i = 0; i < 5; i++) {
      _hands[PlayerRole.host]!.add(_drawPile.removeLast());
      _hands[PlayerRole.guest]!.add(_drawPile.removeLast());
    }

    final first = _drawPile.removeLast();
    _discardPile.add(first);
    _activeSuit = first.suit;
    _turn = starter;

    // Спецэффект 1-й открытой карты действует на первого игрока:
    if (first.rank == 6) {
      _mustCoverSix = true;
    } else if (first.rank == 7) {
      _pendingDrawCount = 2;
    } else if (first.rank == 14) {
      _turn = starter.opposite;
    } else if (first.rank == 13 && first.suit == 'spades') {
      _drawCards(starter, 4);
      _turn = starter.opposite;
    }
  }

  @override
  void applyDrawAgreement() {
    if (!isGameOver) {
      _endedByResign = true;
      _matchWinner = null;
      _roundSummary = 'Ничья по соглашению.';
    }
  }

  @override
  void applyResign(PlayerRole actor) {
    if (!isGameOver) {
      _endedByResign = true;
      _matchWinner = actor.opposite;
      _roundSummary = 'Победа (соперник сдался).';
    }
  }

  bool canPlayCard(Card101 card) {
    if (_pendingDrawCount > 0) {
      return card.rank == 7;
    }
    if (_mustCoverSix) {
      return card.rank == 6 || card.rank == 12 || card.suit == _activeSuit;
    }
    if (card.rank == 12) {
      return true; // Дама кладётся на любую карту
    }
    return card.suit == _activeSuit || card.rank == topCard.rank;
  }

  bool _drawOneCard(PlayerRole role) {
    if (_drawPile.isEmpty) {
      if (_discardPile.length <= 1) {
        return false;
      }
      final top = _discardPile.removeLast();
      _drawPile.addAll(_discardPile);
      _discardPile
        ..clear()
        ..add(top);
      _drawPile.shuffle(_random);
    }
    _hands[role]!.add(_drawPile.removeLast());
    return true;
  }

  void _drawCards(PlayerRole role, int count) {
    for (var i = 0; i < count; i++) {
      if (!_drawOneCard(role)) {
        break;
      }
    }
  }

  @override
  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action) {
    if (isGameOver) {
      return const ActionResult.rejected('Матч уже завершён.');
    }

    final kind = action['kind'];
    if (kind == 'next_round') {
      if (!_roundOver) {
        return const ActionResult.rejected('Текущий раунд ещё идёт.');
      }
      _startNewRound(starter: _roundWinner ?? PlayerRole.host);
      return const ActionResult.ok();
    }

    if (_roundOver) {
      return const ActionResult.rejected('Раунд завершён. Начните следующий.');
    }
    if (actor != _turn) {
      return const ActionResult.rejected('Сейчас ход соперника.');
    }

    if (kind == 'draw') {
      if (_pendingDrawCount > 0) {
        _drawCards(actor, _pendingDrawCount);
        _pendingDrawCount = 0;
        _drewThisTurn = false;
        _turn = actor.opposite;
        return const ActionResult.ok();
      }
      if (_mustCoverSix) {
        // При непокрытой шестёрке игрок добирает до тех пор, пока не покроет (или пока есть карты)
        if (_drawOneCard(actor)) {
          return const ActionResult.ok();
        }
        _mustCoverSix = false;
        _turn = actor.opposite;
        return const ActionResult.ok();
      }
      if (_drewThisTurn) {
        return const ActionResult.rejected(
          'В этот ход карта уже взята — сыграйте её или нажмите «Пас».',
        );
      }
      _drawOneCard(actor);
      final drawn = _hands[actor]!.last;
      if (canPlayCard(drawn)) {
        _drewThisTurn = true;
      } else {
        _drewThisTurn = false;
        _turn = actor.opposite;
      }
      return const ActionResult.ok();
    }

    if (kind == 'pass') {
      if (!_drewThisTurn || _mustCoverSix || _pendingDrawCount > 0) {
        return const ActionResult.rejected('Нельзя пропустить ход сейчас.');
      }
      _drewThisTurn = false;
      _turn = actor.opposite;
      return const ActionResult.ok();
    }

    if (kind == 'play') {
      final rank = action['rank'];
      final suit = action['suit'];
      if (rank is! int || suit is! String) {
        return const ActionResult.rejected('Некорректная карта.');
      }
      final card = Card101(rank, suit);
      final hand = _hands[actor]!;
      final idx = hand.indexOf(card);
      if (idx == -1) {
        return const ActionResult.rejected('Этой карты нет в руке.');
      }
      if (!canPlayCard(card)) {
        return const ActionResult.rejected(
          'Эту карту сейчас нельзя сыграть.',
        );
      }

      String nextSuit = card.suit;
      if (card.rank == 12) {
        final chosenSuit = action['chosenSuit'] as String?;
        if (chosenSuit == null || !suits.contains(chosenSuit)) {
          return const ActionResult.rejected('Выберите масть для Дамы.');
        }
        nextSuit = chosenSuit;
      }

      hand.removeAt(idx);
      _discardPile.add(card);
      _activeSuit = nextSuit;
      _drewThisTurn = false;

      if (card.rank == 6) {
        _mustCoverSix = true;
        // По правилам 101 шестёрку нужно обязательно покрыть (даже если она была последней)
        _turn = actor;
        return const ActionResult.ok();
      }

      _mustCoverSix = false;

      if (card.rank == 7) {
        _pendingDrawCount += 2;
        if (hand.isEmpty) {
          _drawCards(actor.opposite, _pendingDrawCount);
          _pendingDrawCount = 0;
          _finishRound(winner: actor, finishingCard: card);
          return const ActionResult.ok();
        }
        _turn = actor.opposite;
        return const ActionResult.ok();
      }

      if (card.rank == 13 && card.suit == 'spades') {
        _drawCards(actor.opposite, 4);
        if (hand.isEmpty) {
          _finishRound(winner: actor, finishingCard: card);
          return const ActionResult.ok();
        }
        _turn = actor; // Соперник пропускает ход
        return const ActionResult.ok();
      }

      if (hand.isEmpty) {
        _finishRound(winner: actor, finishingCard: card);
        return const ActionResult.ok();
      }

      if (card.rank == 14) {
        _turn = actor; // Туз — пропуск хода соперником
      } else {
        _turn = actor.opposite;
      }
      return const ActionResult.ok();
    }

    return const ActionResult.rejected('Неизвестное действие.');
  }

  void _finishRound({
    required PlayerRole winner,
    required Card101 finishingCard,
  }) {
    _roundOver = true;
    _roundWinner = winner;
    final loser = winner.opposite;

    var added = 0;
    for (final c in _hands[loser]!) {
      added += c.penaltyPoints;
    }

    _scores[loser] = _scores[loser]! + added;

    // Списание очков, если раунд завершён Дамой
    if (finishingCard.rank == 12) {
      final bonus = finishingCard.suit == 'spades' ? 40 : 20;
      _scores[winner] = max(0, _scores[winner]! - bonus);
    }

    // Ровно 101 очко сгорает до 0!
    for (final role in PlayerRole.values) {
      if (_scores[role] == 101) {
        _scores[role] = 0;
      }
    }

    if (_scores[loser]! > 101) {
      _matchWinner = winner;
      _roundSummary =
          'Конец матча! У проигравшего ${_scores[loser]} очков (>101).';
    } else {
      _roundSummary =
          'Раунд $_roundNumber завершён! Счёт: ${_scores[PlayerRole.host]} : ${_scores[PlayerRole.guest]}';
    }
  }

  String _suitRussian(String suit) {
    switch (suit) {
      case 'spades':
        return 'Пики';
      case 'clubs':
        return 'Трефы';
      case 'hearts':
        return 'Черви';
      case 'diamonds':
        return 'Бубны';
      default:
        return suit;
    }
  }

  @override
  Map<String, dynamic> serializeForRole(PlayerRole viewer) {
    final opponent = viewer.opposite;
    final isMyTurn = !isGameOver && !_roundOver && _turn == viewer;

    String statusText;
    if (isGameOver) {
      if (_endedByResign && _matchWinner == null) {
        statusText = _roundSummary;
      } else {
        statusText = _matchWinner == viewer
            ? 'Победа в 101! $_roundSummary'
            : 'Поражение в 101. $_roundSummary';
      }
    } else if (_roundOver) {
      statusText = _roundSummary;
    } else if (_pendingDrawCount > 0) {
      statusText = isMyTurn
          ? 'Перебейте 7-кой или возьмите +$_pendingDrawCount карты'
          : 'Соперник отвечает на +$_pendingDrawCount';
    } else if (_mustCoverSix) {
      statusText = isMyTurn
          ? 'Покройте 6-ку (масть ${_suitRussian(_activeSuit)}, 6 или Дама)!'
          : 'Соперник покрывает 6-ку...';
    } else {
      statusText = isMyTurn
          ? 'Ваш ход • Масть: ${_suitRussian(_activeSuit)}'
          : 'Ход соперника • Масть: ${_suitRussian(_activeSuit)}';
    }

    return <String, dynamic>{
      'variant': Uno101Variant.oneHundredOne.wireName,
      'variantTitle': Uno101Variant.oneHundredOne.russianTitle,
      'roundNumber': _roundNumber,
      'myScore': _scores[viewer] ?? 0,
      'opponentScore': _scores[opponent] ?? 0,
      'isMyTurn': isMyTurn,
      'roundOver': _roundOver,
      'isGameOver': isGameOver,
      'statusText': statusText,
      'activeSuit': _activeSuit,
      'activeSuitTitle': _suitRussian(_activeSuit),
      'topCard': topCard.toJson(),
      'drawPileCount': _drawPile.length,
      'pendingDrawCount': _pendingDrawCount,
      'mustCoverSix': _mustCoverSix,
      'canPass': isMyTurn && _drewThisTurn && !_mustCoverSix && _pendingDrawCount == 0,
      'myHand':
          _hands[viewer]!.map((c) => c.toJson()).toList(growable: false),
      'opponentCardCount': _hands[opponent]!.length,
    };
  }
}
