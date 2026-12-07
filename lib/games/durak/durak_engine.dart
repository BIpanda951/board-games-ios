import 'dart:math';

import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../game_engine.dart';
import 'durak_models.dart';

/// Полный авторитетный движок игры «Дурак» (Подкидной и Переводной, 24 или 36 карт).
class DurakEngine implements GameEngine {
  DurakEngine({
    Random? random,
    this.mode = DurakMode.throwIn,
    this.deckSize = 36,
  }) : _random = random ?? Random() {
    assert(deckSize == 24 || deckSize == 36);
    reset();
  }

  static const List<String> suits = <String>[
    'spades',
    'clubs',
    'hearts',
    'diamonds',
  ];

  final Random _random;
  final DurakMode mode;
  final int deckSize;

  final Map<PlayerRole, List<DurakCard>> _hands =
      <PlayerRole, List<DurakCard>>{
    PlayerRole.host: <DurakCard>[],
    PlayerRole.guest: <DurakCard>[],
  };

  List<DurakCard> _deck = <DurakCard>[];
  final List<DurakPair> _table = <DurakPair>[];
  int _discardCount = 0;

  late String _trumpSuit;
  DurakCard? _trumpCard;

  PlayerRole _attacker = PlayerRole.host;
  PlayerRole _defender = PlayerRole.guest;
  PlayerRole _startingSide = PlayerRole.host;

  bool _hadFirstBito = false;
  bool _defenderTaking = false;
  int _defenderStartHandSize = 6;
  DurakStatus _status = DurakStatus.playing;

  @override
  GameType get gameType => GameType.durak;

  @override
  bool get isGameOver => _status.isGameOver;

  PlayerRole get attacker => _attacker;
  PlayerRole get defender => _defender;
  String get trumpSuit => _trumpSuit;
  DurakCard? get trumpCard => _trumpCard;
  bool get hadFirstBito => _hadFirstBito;
  bool get defenderTaking => _defenderTaking;
  int get boutMaxPairs => _hadFirstBito ? 6 : 5;
  int get deckCount => _deck.length;
  int get discardCount => _discardCount;
  DurakStatus get status => _status;
  List<DurakCard> handOf(PlayerRole role) =>
      List<DurakCard>.unmodifiable(_hands[role]!);
  List<DurakPair> get table => List<DurakPair>.unmodifiable(_table);

  @override
  void reset({bool swapSides = false}) {
    _startingSide = swapSides ? _startingSide.opposite : PlayerRole.host;
    _table.clear();
    _discardCount = 0;
    _hadFirstBito = false;
    _defenderTaking = false;
    _status = DurakStatus.playing;

    _deck = _buildDeck();
    _deck.shuffle(_random);

    // Нижняя карта колоды — козырь, кладётся открытой поперёк под колоду.
    _trumpCard = _deck.first;
    _trumpSuit = _trumpCard!.suit;

    _hands[PlayerRole.host] = <DurakCard>[];
    _hands[PlayerRole.guest] = <DurakCard>[];
    for (var i = 0; i < 6; i++) {
      _hands[PlayerRole.host]!.add(_deck.removeLast());
      _hands[PlayerRole.guest]!.add(_deck.removeLast());
    }

    _attacker = _pickInitialAttacker();
    _defender = _attacker.opposite;
    _defenderStartHandSize = _hands[_defender]!.length;
    _sortHands();
  }

  /// Настройка тестовой партии для unit-тестов.
  void setupCustomState({
    required List<DurakCard> hostHand,
    required List<DurakCard> guestHand,
    required List<DurakCard> deckBottomToTop,
    required String trumpSuit,
    PlayerRole attacker = PlayerRole.host,
    bool hadFirstBito = false,
  }) {
    _hands[PlayerRole.host] = List<DurakCard>.from(hostHand);
    _hands[PlayerRole.guest] = List<DurakCard>.from(guestHand);
    _deck = List<DurakCard>.from(deckBottomToTop);
    _trumpSuit = trumpSuit;
    _trumpCard = _deck.isNotEmpty ? _deck.first : null;
    _table.clear();
    _discardCount = 0;
    _attacker = attacker;
    _defender = attacker.opposite;
    _hadFirstBito = hadFirstBito;
    _defenderTaking = false;
    _defenderStartHandSize = _hands[_defender]!.length;
    _status = DurakStatus.playing;
    _sortHands();
  }

  List<DurakCard> _buildDeck() {
    final minRank = deckSize == 24 ? 9 : 6;
    final cards = <DurakCard>[];
    for (final suit in suits) {
      for (var r = minRank; r <= 14; r++) {
        cards.add(DurakCard(r, suit));
      }
    }
    return cards;
  }

  PlayerRole _pickInitialAttacker() {
    DurakCard? hostLowest;
    for (final c in _hands[PlayerRole.host]!) {
      if (c.suit == _trumpSuit &&
          (hostLowest == null || c.rank < hostLowest.rank)) {
        hostLowest = c;
      }
    }
    DurakCard? guestLowest;
    for (final c in _hands[PlayerRole.guest]!) {
      if (c.suit == _trumpSuit &&
          (guestLowest == null || c.rank < guestLowest.rank)) {
        guestLowest = c;
      }
    }
    if (hostLowest != null && guestLowest != null) {
      return hostLowest.rank <= guestLowest.rank
          ? PlayerRole.host
          : PlayerRole.guest;
    }
    if (hostLowest != null) {
      return PlayerRole.host;
    }
    if (guestLowest != null) {
      return PlayerRole.guest;
    }
    return _startingSide;
  }

  void _sortHands() {
    int cmp(DurakCard a, DurakCard b) {
      final aT = a.suit == _trumpSuit ? 1 : 0;
      final bT = b.suit == _trumpSuit ? 1 : 0;
      if (aT != bT) return aT.compareTo(bT);
      if (a.rank != b.rank) return a.rank.compareTo(b.rank);
      return a.suit.compareTo(b.suit);
    }

    _hands[PlayerRole.host]!.sort(cmp);
    _hands[PlayerRole.guest]!.sort(cmp);
  }

  @override
  void applyDrawAgreement() {
    if (!isGameOver) {
      _status = DurakStatus.draw;
    }
  }

  @override
  void applyResign(PlayerRole actor) {
    if (isGameOver) {
      return;
    }
    _status = actor == PlayerRole.host
        ? DurakStatus.guestWinsResign
        : DurakStatus.hostWinsResign;
  }

  bool canBeat(DurakCard attack, DurakCard defense) {
    if (defense.suit == attack.suit) {
      return defense.rank > attack.rank;
    }
    return defense.suit == _trumpSuit && attack.suit != _trumpSuit;
  }

  Set<int> _tableRanks() {
    final ranks = <int>{};
    for (final p in _table) {
      ranks.add(p.attack.rank);
      if (p.defense != null) {
        ranks.add(p.defense!.rank);
      }
    }
    return ranks;
  }

  bool _canAttackOrThrowIn(DurakCard card) {
    final maxForBout = min(boutMaxPairs, _defenderStartHandSize);
    if (_table.length >= maxForBout) {
      return false;
    }
    if (_table.isEmpty) {
      return true;
    }
    return _tableRanks().contains(card.rank);
  }

  bool _canTransferWith(DurakCard card) {
    if (mode != DurakMode.transfer || _table.isEmpty || _defenderTaking) {
      return false;
    }
    if (_table.any((p) => p.isDefended)) {
      return false;
    }
    if (card.rank != _table.first.attack.rank) {
      return false;
    }
    // Перевод невозможен, если у оппонента меньше карт, чем станет на столе
    final nextBoutLimit = min(boutMaxPairs, _hands[_attacker]!.length);
    return _table.length + 1 <= nextBoutLimit;
  }

  @override
  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action) {
    if (isGameOver) {
      return const ActionResult.rejected('Партия уже завершена.');
    }

    final kind = action['kind'];
    switch (kind) {
      case 'attack':
        return _handleAttack(actor, action);
      case 'defend':
        return _handleDefend(actor, action);
      case 'transfer':
        return _handleTransfer(actor, action);
      case 'take':
        return _handleTake(actor);
      case 'finish_take':
        return _handleFinishTake(actor);
      case 'bito':
        return _handleBito(actor);
      default:
        return const ActionResult.rejected('Неизвестное действие.');
    }
  }

  DurakCard? _takeCardFromHand(PlayerRole actor, Map<String, dynamic> action) {
    final rank = action['rank'];
    final suit = action['suit'];
    if (rank is! int || suit is! String) {
      return null;
    }
    final hand = _hands[actor]!;
    final idx = hand.indexWhere((c) => c.rank == rank && c.suit == suit);
    if (idx == -1) {
      return null;
    }
    return hand.removeAt(idx);
  }

  ActionResult _handleAttack(PlayerRole actor, Map<String, dynamic> action) {
    if (actor != _attacker) {
      return const ActionResult.rejected('Сейчас подкидывает другой игрок.');
    }
    final rank = action['rank'];
    final suit = action['suit'];
    if (rank is! int || suit is! String) {
      return const ActionResult.rejected('Некорректная карта.');
    }
    final candidate = DurakCard(rank, suit);
    if (!_hands[actor]!.contains(candidate)) {
      return const ActionResult.rejected('Этой карты нет у вас на руках.');
    }
    if (!_canAttackOrThrowIn(candidate)) {
      return const ActionResult.rejected(
        'Нельзя подкинуть эту карту (проверьте достоинство или лимит стола).',
      );
    }

    _takeCardFromHand(actor, action);
    if (_table.isEmpty) {
      _defenderStartHandSize = _hands[_defender]!.length;
    }
    _table.add(DurakPair(attack: candidate));
    _checkWinCondition();
    return const ActionResult.ok();
  }

  ActionResult _handleDefend(PlayerRole actor, Map<String, dynamic> action) {
    if (actor != _defender) {
      return const ActionResult.rejected('Сейчас отбивается соперник.');
    }
    if (_defenderTaking) {
      return const ActionResult.rejected('Вы уже нажали «Беру».');
    }
    final undefendedIndices = <int>[];
    for (var i = 0; i < _table.length; i++) {
      if (!_table[i].isDefended) {
        undefendedIndices.add(i);
      }
    }
    if (undefendedIndices.isEmpty) {
      return const ActionResult.rejected('На столе нет неотбитых карт.');
    }

    final requestedIdx = action['pairIndex'];
    final targetIdx = requestedIdx is int
        ? requestedIdx
        : undefendedIndices.first;
    if (targetIdx < 0 ||
        targetIdx >= _table.length ||
        _table[targetIdx].isDefended) {
      return const ActionResult.rejected('Выберите неотбитую карту.');
    }

    final rank = action['rank'];
    final suit = action['suit'];
    if (rank is! int || suit is! String) {
      return const ActionResult.rejected('Некорректная карта.');
    }
    final candidate = DurakCard(rank, suit);
    if (!_hands[actor]!.contains(candidate)) {
      return const ActionResult.rejected('Этой карты нет у вас на руках.');
    }
    if (!canBeat(_table[targetIdx].attack, candidate)) {
      return const ActionResult.rejected('Эта карта не бьёт карту атаки.');
    }

    _takeCardFromHand(actor, action);
    _table[targetIdx] = DurakPair(
      attack: _table[targetIdx].attack,
      defense: candidate,
    );

    // Если колода пуста и у защитника закончились карты, проверяем победу/ничью сразу
    if (_deck.isEmpty && _hands[_defender]!.isEmpty) {
      _completeBitoBout();
      return const ActionResult.ok();
    }
    return const ActionResult.ok();
  }

  ActionResult _handleTransfer(PlayerRole actor, Map<String, dynamic> action) {
    if (actor != _defender) {
      return const ActionResult.rejected('Перевести может только отбивающийся.');
    }
    final rank = action['rank'];
    final suit = action['suit'];
    if (rank is! int || suit is! String) {
      return const ActionResult.rejected('Некорректная карта.');
    }
    final candidate = DurakCard(rank, suit);
    if (!_hands[actor]!.contains(candidate)) {
      return const ActionResult.rejected('Этой карты нет у вас на руках.');
    }
    if (!_canTransferWith(candidate)) {
      return const ActionResult.rejected(
        'Перевод невозможен (уже начат отбой, другое достоинство или мало карт у соперника).',
      );
    }

    _takeCardFromHand(actor, action);
    _table.add(DurakPair(attack: candidate));
    final prevAttacker = _attacker;
    _attacker = _defender;
    _defender = prevAttacker;
    _defenderStartHandSize = _hands[_defender]!.length;
    return const ActionResult.ok();
  }

  ActionResult _handleTake(PlayerRole actor) {
    if (actor != _defender) {
      return const ActionResult.rejected('Взять карты может только отбивающийся.');
    }
    if (_defenderTaking) {
      return const ActionResult.rejected('Вы уже забираете карты.');
    }
    if (!_table.any((p) => !p.isDefended)) {
      return const ActionResult.rejected('Все карты уже отбиты.');
    }
    _defenderTaking = true;

    // Если атакующий уже не может ничего подкинуть, сразу завершаем взятие
    final maxForBout = min(boutMaxPairs, _defenderStartHandSize);
    final canAddMore = _table.length < maxForBout &&
        _hands[_attacker]!.any((c) => _tableRanks().contains(c.rank));
    if (!canAddMore) {
      _completeTakeBout();
    }
    return const ActionResult.ok();
  }

  ActionResult _handleFinishTake(PlayerRole actor) {
    if (actor != _attacker) {
      return const ActionResult.rejected('Завершить докидывание должен атакующий.');
    }
    if (!_defenderTaking) {
      return const ActionResult.rejected('Соперник не нажимал «Беру».');
    }
    _completeTakeBout();
    return const ActionResult.ok();
  }

  ActionResult _handleBito(PlayerRole actor) {
    if (actor != _attacker) {
      return const ActionResult.rejected('Объявить «Бито» может только ходивший.');
    }
    if (_table.isEmpty) {
      return const ActionResult.rejected('На столе нет карт.');
    }
    if (_defenderTaking) {
      return const ActionResult.rejected('Соперник забирает карты — нажмите «Пас».');
    }
    if (_table.any((p) => !p.isDefended)) {
      return const ActionResult.rejected('На столе остались неотбитые карты.');
    }

    _completeBitoBout();
    return const ActionResult.ok();
  }

  void _completeBitoBout() {
    for (final p in _table) {
      _discardCount += p.defense != null ? 2 : 1;
    }
    _table.clear();
    _hadFirstBito = true;
    _defenderTaking = false;

    _drawUpToSix();
    _checkWinCondition();
    if (!isGameOver) {
      final oldAttacker = _attacker;
      _attacker = _defender;
      _defender = oldAttacker;
      _defenderStartHandSize = _hands[_defender]!.length;
    }
  }

  void _completeTakeBout() {
    for (final p in _table) {
      _hands[_defender]!.add(p.attack);
      if (p.defense != null) {
        _hands[_defender]!.add(p.defense!);
      }
    }
    _table.clear();
    _defenderTaking = false;

    // Добирает только атакующий (первым и единственным, т.к. защитник брал)
    _drawForPlayer(_attacker);
    _sortHands();
    _checkWinCondition();
    if (!isGameOver) {
      // Инициатива хода остаётся за атакующим
      _defenderStartHandSize = _hands[_defender]!.length;
    }
  }

  /// Добор строго до 6 карт: сначала ходивший (_attacker), затем отбивавшийся (_defender).
  void _drawUpToSix() {
    _drawForPlayer(_attacker);
    _drawForPlayer(_defender);
    _sortHands();
  }

  void _drawForPlayer(PlayerRole role) {
    final hand = _hands[role]!;
    while (hand.length < 6 && _deck.isNotEmpty) {
      hand.add(_deck.removeLast());
      if (_deck.isEmpty) {
        _trumpCard = null;
      }
    }
  }

  void _checkWinCondition() {
    if (_deck.isNotEmpty) {
      return;
    }
    final hostEmpty = _hands[PlayerRole.host]!.isEmpty;
    final guestEmpty = _hands[PlayerRole.guest]!.isEmpty;
    if (hostEmpty && guestEmpty) {
      _status = DurakStatus.draw;
    } else if (hostEmpty) {
      _status = DurakStatus.hostWins;
    } else if (guestEmpty) {
      _status = DurakStatus.guestWins;
    }
  }

  String _russianStatusText(PlayerRole viewer) {
    switch (_status) {
      case DurakStatus.hostWins:
        return viewer == PlayerRole.host
            ? 'Победа! Вы вышли из игры первым'
            : 'Поражение — вы остались дураком';
      case DurakStatus.guestWins:
        return viewer == PlayerRole.guest
            ? 'Победа! Вы вышли из игры первым'
            : 'Поражение — вы остались дураком';
      case DurakStatus.draw:
        return 'Ничья — карты закончились у обоих!';
      case DurakStatus.hostWinsResign:
        return viewer == PlayerRole.host
            ? 'Вы победили (соперник сдался)'
            : 'Вы сдались';
      case DurakStatus.guestWinsResign:
        return viewer == PlayerRole.guest
            ? 'Вы победили (соперник сдался)'
            : 'Вы сдались';
      case DurakStatus.playing:
        if (_defenderTaking) {
          return viewer == _attacker
              ? 'Соперник берёт — подкиньте ещё или нажмите «Пас»'
              : 'Вы забираете карты. Ожидаем соперника...';
        }
        if (_table.isEmpty) {
          return viewer == _attacker
              ? 'Ваш ход — выберите карту для атаки'
              : 'Ход соперника...';
        }
        final hasUndefended = _table.any((p) => !p.isDefended);
        if (hasUndefended) {
          return viewer == _defender
              ? 'Отбивайтесь! (или нажмите «Беру»)'
              : 'Соперник отбивается...';
        }
        return viewer == _attacker
            ? 'Отбито! Подкиньте или нажмите «Бито»'
            : 'Вы отбились. Ожидание соперника...';
    }
  }

  @override
  Map<String, dynamic> serializeForRole(PlayerRole viewer) {
    final opponent = viewer.opposite;
    final hasUndefended = _table.any((p) => !p.isDefended);
    final canBito = !isGameOver &&
        viewer == _attacker &&
        _table.isNotEmpty &&
        !_defenderTaking &&
        !hasUndefended;
    final canTake = !isGameOver &&
        viewer == _defender &&
        !_defenderTaking &&
        hasUndefended;
    final canPassTake =
        !isGameOver && viewer == _attacker && _defenderTaking;

    return <String, dynamic>{
      'mode': mode.wireName,
      'modeTitle': mode.russianTitle,
      'deckSize': deckSize,
      'trumpSuit': _trumpSuit,
      'trumpCard': _trumpCard?.toJson(),
      'deckCount': _deck.length,
      'discardCount': _discardCount,
      'hadFirstBito': _hadFirstBito,
      'boutMaxPairs': boutMaxPairs,
      'isAttacker': viewer == _attacker,
      'isDefender': viewer == _defender,
      'defenderTaking': _defenderTaking,
      'isGameOver': isGameOver,
      'status': _status.wireName,
      'statusText': _russianStatusText(viewer),
      'canBito': canBito,
      'canTake': canTake,
      'canPassTake': canPassTake,
      'myHand': _hands[viewer]!
          .map((c) => c.toJson())
          .toList(growable: false),
      'opponentCardCount': _hands[opponent]!.length,
      'table': _table.map((p) => p.toJson()).toList(growable: false),
    };
  }
}
