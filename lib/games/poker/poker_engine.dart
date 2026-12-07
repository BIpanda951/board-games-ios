import 'dart:math';

import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../game_engine.dart';
import 'poker_hand_evaluator.dart';
import 'poker_models.dart';

/// Полный авторитетный движок Техасского холдема Heads-Up (1 на 1).
class PokerEngine implements GameEngine {
  PokerEngine({
    Random? random,
    this.initialStack = startingStack,
    this.initialSmallBlind = smallBlind,
    this.initialBigBlind = bigBlind,
    this.blindIncreaseHands = 0,
  }) : _random = random ?? Random() {
    reset();
  }

  static const int startingStack = 1000;
  static const int smallBlind = 10;
  static const int bigBlind = 20;

  final Random _random;
  final int initialStack;
  final int initialSmallBlind;
  final int initialBigBlind;
  final int blindIncreaseHands;

  int get currentSmallBlind {
    if (blindIncreaseHands <= 0 || _handNumber <= 1) {
      return initialSmallBlind;
    }
    final level = (_handNumber - 1) ~/ blindIncreaseHands;
    final mult = 1 << level.clamp(0, 6);
    return initialSmallBlind * mult;
  }

  int get currentBigBlind {
    if (blindIncreaseHands <= 0 || _handNumber <= 1) {
      return initialBigBlind;
    }
    final level = (_handNumber - 1) ~/ blindIncreaseHands;
    final mult = 1 << level.clamp(0, 6);
    return initialBigBlind * mult;
  }

  final Map<PlayerRole, int> _stacks = <PlayerRole, int>{
    PlayerRole.host: startingStack,
    PlayerRole.guest: startingStack,
  };
  final Map<PlayerRole, int> _streetBets = <PlayerRole, int>{
    PlayerRole.host: 0,
    PlayerRole.guest: 0,
  };
  final Map<PlayerRole, int> _totalCommitted = <PlayerRole, int>{
    PlayerRole.host: 0,
    PlayerRole.guest: 0,
  };
  final Map<PlayerRole, List<PlayingCard>> _holeCards =
      <PlayerRole, List<PlayingCard>>{
    PlayerRole.host: <PlayingCard>[],
    PlayerRole.guest: <PlayingCard>[],
  };

  List<PlayingCard> _deck = <PlayingCard>[];
  final List<PlayingCard> _communityCards = <PlayingCard>[];
  final Set<PlayerRole> _actedThisStreet = <PlayerRole>{};

  PlayerRole _dealer = PlayerRole.host;
  PlayerRole _turn = PlayerRole.host;
  PokerStreet _street = PokerStreet.preflop;

  int _pot = 0;
  int _currentBet = 0;
  int _lastRaiseIncrement = bigBlind;
  int _handNumber = 0;

  PlayerRole? _foldedBy;
  PlayerRole? _winner;
  bool _isSplitPot = false;
  bool _matchOverByResign = false;
  String _resultSummary = '';
  String _hostHandTitle = '';
  String _guestHandTitle = '';

  @override
  GameType get gameType => GameType.poker;

  /// В покере отдельная партия может продолжаться раздачу за раздачей,
  /// а реванш/выход доступны всегда в меню или после сдачи.
  @override
  bool get isGameOver => _matchOverByResign;

  PlayerRole get dealer => _dealer;
  PlayerRole get turn => _turn;
  PokerStreet get street => _street;
  int get pot => _pot;
  int get currentBet => _currentBet;
  int get handNumber => _handNumber;
  int stackOf(PlayerRole role) => _stacks[role] ?? 0;
  int streetBetOf(PlayerRole role) => _streetBets[role] ?? 0;
  List<PlayingCard> holeCardsOf(PlayerRole role) =>
      List<PlayingCard>.unmodifiable(_holeCards[role] ?? const <PlayingCard>[]);
  List<PlayingCard> get communityCards =>
      List<PlayingCard>.unmodifiable(_communityCards);

  @override
  void reset({bool swapSides = false}) {
    _stacks[PlayerRole.host] = initialStack;
    _stacks[PlayerRole.guest] = initialStack;
    _dealer = swapSides ? PlayerRole.guest : PlayerRole.host;
    _handNumber = 0;
    _matchOverByResign = false;
    _startNewHand(rotateDealer: false);
  }

  /// Запускает тестовую раздачу с фиксированной колодой/стеками для unit-тестов.
  void setupTestHand({
    required PlayerRole dealer,
    int hostStack = startingStack,
    int guestStack = startingStack,
    required List<PlayingCard> hostHole,
    required List<PlayingCard> guestHole,
    required List<PlayingCard> boardCards,
  }) {
    _stacks[PlayerRole.host] = hostStack;
    _stacks[PlayerRole.guest] = guestStack;
    _dealer = dealer;
    _handNumber = 1;
    _matchOverByResign = false;
    _prepareHandState();

    _holeCards[PlayerRole.host] = List<PlayingCard>.from(hostHole);
    _holeCards[PlayerRole.guest] = List<PlayingCard>.from(guestHole);
    _deck = List<PlayingCard>.from(boardCards.reversed);

    _postBlindsAndCheckAllIn();
  }

  @override
  void applyDrawAgreement() {
    if (!isGameOver) {
      _matchOverByResign = true;
      _resultSummary = 'Игра завершена по соглашению.';
    }
  }

  @override
  void applyResign(PlayerRole actor) {
    if (isGameOver) {
      return;
    }
    _matchOverByResign = true;
    _winner = actor.opposite;
    _resultSummary = '${actor.opposite.russianLabel} победил (соперник сдался).';
  }

  void _startNewHand({required bool rotateDealer}) {
    if (rotateDealer) {
      _dealer = _dealer.opposite;
    }
    _handNumber += 1;
    _prepareHandState();

    _deck = _buildShuffledDeck();
    _holeCards[PlayerRole.host] = <PlayingCard>[_deck.removeLast(), _deck.removeLast()];
    _holeCards[PlayerRole.guest] = <PlayingCard>[_deck.removeLast(), _deck.removeLast()];

    _postBlindsAndCheckAllIn();
  }

  void _prepareHandState() {
    _street = PokerStreet.preflop;
    _communityCards.clear();
    _streetBets[PlayerRole.host] = 0;
    _streetBets[PlayerRole.guest] = 0;
    _totalCommitted[PlayerRole.host] = 0;
    _totalCommitted[PlayerRole.guest] = 0;
    _actedThisStreet.clear();
    _pot = 0;
    _currentBet = 0;
    _lastRaiseIncrement = currentBigBlind;
    _foldedBy = null;
    _winner = null;
    _isSplitPot = false;
    _resultSummary = '';
    _hostHandTitle = '';
    _guestHandTitle = '';
  }

  void _postBlindsAndCheckAllIn() {
    final sbPlayer = _dealer;
    final bbPlayer = _dealer.opposite;

    _commitChips(sbPlayer, currentSmallBlind);
    _commitChips(bbPlayer, currentBigBlind);

    _currentBet = _streetBets[sbPlayer]! > _streetBets[bbPlayer]!
        ? _streetBets[sbPlayer]!
        : _streetBets[bbPlayer]!;
    _lastRaiseIncrement = currentBigBlind;

    // Строго по Heads-Up: на префлопе первым ходит дилер (малый блайнд).
    _turn = sbPlayer;

    // Если оба или один уже в олл-ине с блайндов и второй не может/не должен добирать:
    if (_stacks[sbPlayer] == 0 && _stacks[bbPlayer] == 0) {
      _refundExcessAllInAndRunOut();
    } else if (_stacks[sbPlayer] == 0 &&
        _streetBets[bbPlayer]! >= _streetBets[sbPlayer]!) {
      _refundExcessAllInAndRunOut();
    }
  }

  List<PlayingCard> _buildShuffledDeck() {
    final cards = <PlayingCard>[];
    for (final suit in CardSuit.values) {
      for (var rank = 2; rank <= 14; rank++) {
        cards.add(PlayingCard(rank, suit));
      }
    }
    cards.shuffle(_random);
    return cards;
  }

  void _commitChips(PlayerRole player, int desiredAmount) {
    final stack = _stacks[player]!;
    final actual = desiredAmount > stack ? stack : desiredAmount;
    _stacks[player] = stack - actual;
    _streetBets[player] = _streetBets[player]! + actual;
    _totalCommitted[player] = _totalCommitted[player]! + actual;
    _pot += actual;
  }

  @override
  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action) {
    if (isGameOver) {
      return const ActionResult.rejected('Матч завершён.');
    }

    final kind = action['kind'];
    if (kind == 'rebuy') {
      if (_street != PokerStreet.showdown) {
        return const ActionResult.rejected(
          'Докупка возможна только между раздачами.',
        );
      }
      if ((_stacks[actor] ?? 0) > 0) {
        return const ActionResult.rejected('У вас ещё есть фишки.');
      }
      _stacks[actor] = initialStack;
      return const ActionResult.ok();
    }

    if (kind == 'next_hand') {
      if (_street != PokerStreet.showdown) {
        return const ActionResult.rejected('Текущая раздача ещё не закончена.');
      }
      if (_stacks[PlayerRole.host]! <= 0 || _stacks[PlayerRole.guest]! <= 0) {
        return const ActionResult.rejected(
          'Игроку без фишек нужно нажать «Докупить фишки».',
        );
      }
      _startNewHand(rotateDealer: true);
      return const ActionResult.ok();
    }

    if (_street == PokerStreet.showdown) {
      return const ActionResult.rejected('Раздача завершена. Начните новую.');
    }
    if (actor != _turn) {
      return const ActionResult.rejected('Сейчас ход соперника.');
    }

    final myBet = _streetBets[actor]!;
    final myStack = _stacks[actor]!;
    final toCall = (_currentBet - myBet).clamp(0, myStack);

    switch (kind) {
      case 'fold':
        _foldedBy = actor;
        _winner = actor.opposite;
        _stacks[_winner!] = _stacks[_winner!]! + _pot;
        _street = PokerStreet.showdown;
        _resultSummary = 'Фолд. Банк ($_pot) забирает соперник.';
        return const ActionResult.ok();

      case 'check':
        if (_currentBet > myBet) {
          return const ActionResult.rejected(
            'Нельзя сделать чек, нужно уравнять ставку или сбросить.',
          );
        }
        _actedThisStreet.add(actor);
        _advanceAfterAction(actor);
        return const ActionResult.ok();

      case 'call':
        if (_currentBet <= myBet) {
          return const ActionResult.rejected('Нечего уравнивать — можно сделать чек.');
        }
        _commitChips(actor, toCall);
        _actedThisStreet.add(actor);
        _advanceAfterAction(actor);
        return const ActionResult.ok();

      case 'all_in':
        if (myStack <= 0) {
          return const ActionResult.rejected('Фишек не осталось.');
        }
        final newTotalBet = myBet + myStack;
        final prevBet = _currentBet;
        _commitChips(actor, myStack);
        if (newTotalBet > prevBet) {
          final raiseDelta = newTotalBet - prevBet;
          if (raiseDelta >= _lastRaiseIncrement) {
            _lastRaiseIncrement = raiseDelta;
          }
          _currentBet = newTotalBet;
          _actedThisStreet
            ..clear()
            ..add(actor);
        } else {
          _actedThisStreet.add(actor);
        }
        _advanceAfterAction(actor);
        return const ActionResult.ok();

      case 'bet':
      case 'raise':
        final targetAmount = action['amount'];
        if (targetAmount is! int) {
          return const ActionResult.rejected('Укажите размер ставки.');
        }
        if (targetAmount <= _currentBet) {
          return const ActionResult.rejected(
            'Ставка должна превышать текущую ставку.',
          );
        }
        final maxAllowed = myBet + myStack;
        if (targetAmount > maxAllowed) {
          return const ActionResult.rejected('Недостаточно фишек.');
        }
        final minTarget = _currentBet == 0
            ? currentBigBlind
            : _currentBet + _lastRaiseIncrement;
        final isGoingAllIn = targetAmount == maxAllowed;
        if (!isGoingAllIn && targetAmount < minTarget) {
          return ActionResult.rejected(
            'Минимальное повышение: $minTarget.',
          );
        }
        final addChips = targetAmount - myBet;
        final raiseDelta = targetAmount - _currentBet;
        _commitChips(actor, addChips);
        _currentBet = targetAmount;
        if (raiseDelta >= _lastRaiseIncrement) {
          _lastRaiseIncrement = raiseDelta;
        }
        _actedThisStreet
          ..clear()
          ..add(actor);
        _advanceAfterAction(actor);
        return const ActionResult.ok();

      default:
        return const ActionResult.rejected('Неизвестное действие.');
    }
  }

  void _advanceAfterAction(PlayerRole lastActor) {
    final opp = lastActor.opposite;
    final oppStack = _stacks[opp]!;
    final actorStack = _stacks[lastActor]!;
    final betHost = _streetBets[PlayerRole.host]!;
    final betGuest = _streetBets[PlayerRole.guest]!;

    final betsEqual = betHost == betGuest;
    final someoneAllIn = oppStack == 0 || actorStack == 0;

    // Если один игрок в олл-ине, а другой его уже уравнял/перекрыл и походил:
    if (someoneAllIn) {
      final allInPlayer = actorStack == 0 ? lastActor : opp;
      final other = allInPlayer.opposite;
      final allInBet = _streetBets[allInPlayer]!;
      final otherBet = _streetBets[other]!;
      final otherCanSkipAction =
          otherBet >= allInBet && _actedThisStreet.contains(other);
      if (betsEqual || otherCanSkipAction || (actorStack == 0 && oppStack == 0)) {
        _refundExcessAllInAndRunOut();
        return;
      }
      // Иначе даём второму игроку слово, чтобы заколлировать или сбросить
      _turn = opp;
      return;
    }

    if (betsEqual &&
        _actedThisStreet.contains(PlayerRole.host) &&
        _actedThisStreet.contains(PlayerRole.guest)) {
      _goToNextStreet();
      return;
    }

    _turn = opp;
  }

  void _refundExcessAllInAndRunOut() {
    final hostCommitted = _totalCommitted[PlayerRole.host]!;
    final guestCommitted = _totalCommitted[PlayerRole.guest]!;
    if (hostCommitted > guestCommitted && _stacks[PlayerRole.guest] == 0) {
      final excess = hostCommitted - guestCommitted;
      _stacks[PlayerRole.host] = _stacks[PlayerRole.host]! + excess;
      _totalCommitted[PlayerRole.host] = guestCommitted;
      _streetBets[PlayerRole.host] =
          (_streetBets[PlayerRole.host]! - excess).clamp(0, guestCommitted);
      _pot -= excess;
    } else if (guestCommitted > hostCommitted && _stacks[PlayerRole.host] == 0) {
      final excess = guestCommitted - hostCommitted;
      _stacks[PlayerRole.guest] = _stacks[PlayerRole.guest]! + excess;
      _totalCommitted[PlayerRole.guest] = hostCommitted;
      _streetBets[PlayerRole.guest] =
          (_streetBets[PlayerRole.guest]! - excess).clamp(0, hostCommitted);
      _pot -= excess;
    }

    // Автоматическая дораздача всех оставшихся общих карт до шоудауна
    while (_communityCards.length < 5) {
      _communityCards.add(_deck.removeLast());
    }
    _resolveShowdown();
  }

  void _goToNextStreet() {
    _streetBets[PlayerRole.host] = 0;
    _streetBets[PlayerRole.guest] = 0;
    _currentBet = 0;
    _lastRaiseIncrement = currentBigBlind;
    _actedThisStreet.clear();

    switch (_street) {
      case PokerStreet.preflop:
        _street = PokerStreet.flop;
        _communityCards
          ..add(_deck.removeLast())
          ..add(_deck.removeLast())
          ..add(_deck.removeLast());
      case PokerStreet.flop:
        _street = PokerStreet.turn;
        _communityCards.add(_deck.removeLast());
      case PokerStreet.turn:
        _street = PokerStreet.river;
        _communityCards.add(_deck.removeLast());
      case PokerStreet.river:
        _resolveShowdown();
        return;
      case PokerStreet.showdown:
        return;
    }

    // На постфлопе в Heads-Up первым всегда ходит игрок НЕ на кнопке дилера.
    _turn = _dealer.opposite;
  }

  void _resolveShowdown() {
    _street = PokerStreet.showdown;
    final hostEval = PokerHandEvaluator.evaluateBest(
      <PlayingCard>[..._holeCards[PlayerRole.host]!, ..._communityCards],
    );
    final guestEval = PokerHandEvaluator.evaluateBest(
      <PlayingCard>[..._holeCards[PlayerRole.guest]!, ..._communityCards],
    );

    _hostHandTitle = hostEval.category.russianTitle;
    _guestHandTitle = guestEval.category.russianTitle;

    final cmp = hostEval.compareTo(guestEval);
    if (cmp > 0) {
      _winner = PlayerRole.host;
      _isSplitPot = false;
      _stacks[PlayerRole.host] = _stacks[PlayerRole.host]! + _pot;
      _resultSummary = 'Победа с комбинацией: $_hostHandTitle';
    } else if (cmp < 0) {
      _winner = PlayerRole.guest;
      _isSplitPot = false;
      _stacks[PlayerRole.guest] = _stacks[PlayerRole.guest]! + _pot;
      _resultSummary = 'Победа с комбинацией: $_guestHandTitle';
    } else {
      _winner = null;
      _isSplitPot = true;
      final half = _pot ~/ 2;
      final odd = _pot % 2;
      final oddReceiver = _dealer.opposite;
      _stacks[PlayerRole.host] =
          _stacks[PlayerRole.host]! + half + (oddReceiver == PlayerRole.host ? odd : 0);
      _stacks[PlayerRole.guest] =
          _stacks[PlayerRole.guest]! + half + (oddReceiver == PlayerRole.guest ? odd : 0);
      _resultSummary = 'Делёж банка (Split Pot): $_hostHandTitle';
    }
  }

  @override
  Map<String, dynamic> serializeForRole(PlayerRole viewer) {
    final opponent = viewer.opposite;
    final revealOpponent =
        _street == PokerStreet.showdown && _foldedBy == null;

    final myStack = _stacks[viewer]!;
    final oppStack = _stacks[opponent]!;
    final myStreetBet = _streetBets[viewer]!;
    final oppStreetBet = _streetBets[opponent]!;

    final isMyTurn = !isGameOver &&
        _street != PokerStreet.showdown &&
        _turn == viewer;

    final toCall = (_currentBet - myStreetBet).clamp(0, myStack);
    final minBetOrRaise = _currentBet == 0
        ? currentBigBlind
        : _currentBet + _lastRaiseIncrement;
    final maxBetOrRaise = myStreetBet + myStack;

    String statusText;
    if (_matchOverByResign) {
      statusText = _resultSummary;
    } else if (_street == PokerStreet.showdown) {
      if (_foldedBy != null) {
        statusText = _winner == viewer
            ? 'Вы забрали банк $_pot (соперник сбросил)'
            : 'Вы сбросили карты';
      } else if (_isSplitPot) {
        statusText = 'Делёж банка $_pot • ${_viewerHandTitle(viewer)}';
      } else {
        final winTitle =
            _winner == PlayerRole.host ? _hostHandTitle : _guestHandTitle;
        statusText = _winner == viewer
            ? 'Вы выиграли банк $_pot ($winTitle)'
            : 'Соперник выиграл банк $_pot ($winTitle)';
      }
    } else {
      statusText = isMyTurn
          ? '${_street.russianTitle} • Ваш ход'
          : '${_street.russianTitle} • Ход соперника';
    }

    return <String, dynamic>{
      'handNumber': _handNumber,
      'street': _street.wireName,
      'streetTitle': _street.russianTitle,
      'pot': _pot,
      'currentBet': _currentBet,
      'bigBlind': currentBigBlind,
      'smallBlind': currentSmallBlind,
      'isDealer': _dealer == viewer,
      'isMyTurn': isMyTurn,
      'isGameOver': isGameOver,
      'statusText': statusText,
      'resultSummary': _resultSummary,
      'myStack': myStack,
      'opponentStack': oppStack,
      'myStreetBet': myStreetBet,
      'opponentStreetBet': oppStreetBet,
      'toCall': toCall,
      'canCheck': isMyTurn && _currentBet <= myStreetBet,
      'canRaise': isMyTurn && maxBetOrRaise > _currentBet,
      'minBetOrRaise':
          minBetOrRaise > maxBetOrRaise ? maxBetOrRaise : minBetOrRaise,
      'maxBetOrRaise': maxBetOrRaise,
      'needRebuy': _street == PokerStreet.showdown && myStack <= 0,
      'opponentNeedsRebuy': _street == PokerStreet.showdown && oppStack <= 0,
      'myHoleCards': _holeCards[viewer]!
          .map((c) => c.toJson())
          .toList(growable: false),
      // Приватность: карты соперника скрыты (null) до вскрытия.
      'opponentHoleCards': revealOpponent
          ? _holeCards[opponent]!
              .map((c) => c.toJson())
              .toList(growable: false)
          : null,
      'myHandTitle': revealOpponent ? _viewerHandTitle(viewer) : null,
      'opponentHandTitle': revealOpponent ? _viewerHandTitle(opponent) : null,
      'communityCards':
          _communityCards.map((c) => c.toJson()).toList(growable: false),
    };
  }

  String _viewerHandTitle(PlayerRole role) {
    return role == PlayerRole.host ? _hostHandTitle : _guestHandTitle;
  }
}
