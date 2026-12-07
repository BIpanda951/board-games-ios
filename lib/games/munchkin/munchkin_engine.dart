import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../game_engine.dart';
import 'munchkin_cards_doors.dart';
import 'munchkin_cards_treasures.dart';
import 'munchkin_models.dart';

/// Полный авторитетный движок 2D-версии «Манчкин» (168 карт, канонические правила).
class MunchkinEngine implements GameEngine {
  MunchkinEngine({Random? random}) : _random = random ?? Random() {
    reset();
  }

  final Random _random;

  final Map<PlayerRole, MunchkinPlayerState> _players =
      <PlayerRole, MunchkinPlayerState>{};
  final Map<PlayerRole, bool> _respawnPending = <PlayerRole, bool>{
    PlayerRole.host: false,
    PlayerRole.guest: false,
  };

  List<String> _doorDeck = <String>[];
  List<String> _doorDiscard = <String>[];
  List<String> _treasureDeck = <String>[];
  List<String> _treasureDiscard = <String>[];

  PlayerRole _activePlayer = PlayerRole.host;
  PlayerRole _startingSide = PlayerRole.host;
  MunchkinPhase _phase = MunchkinPhase.kickDoor;
  PlayerRole? _winner;

  bool _hasLootedOrFought = false;
  String? _lastOpenedDoorId;

  // Бой
  final List<ActiveCombatMonster> _combatMonsters = <ActiveCombatMonster>[];
  int _playerCombatBonus = 0;
  int _monsterCombatBonus = 0;
  int _charmedTreasures = 0;
  int _warriorBerserkUsed = 0;
  int _clericTurnUsed = 0;
  int _wizardFlightBonus = 0;
  int _wizardFlightUsed = 0;
  bool _halflingRerolledThisCombat = false;
  bool _opponentPassedIntervention = false;

  // Ожидающее отмены Кольцом желаний проклятие
  String? _pendingCurseId;
  PlayerRole? _pendingCurseTarget;

  final List<String> _log = <String>[];

  @override
  GameType get gameType => GameType.munchkin;

  @override
  bool get isGameOver => _winner != null;

  MunchkinPhase get phase => _phase;
  PlayerRole get activePlayer => _activePlayer;
  PlayerRole? get winner => _winner;
  List<ActiveCombatMonster> get combatMonsters =>
      List<ActiveCombatMonster>.unmodifiable(_combatMonsters);

  MunchkinPlayerState playerOf(PlayerRole role) => _players[role]!;

  @override
  void reset({bool swapSides = false}) {
    _startingSide = swapSides ? _startingSide.opposite : PlayerRole.host;
    _activePlayer = _startingSide;
    _phase = MunchkinPhase.kickDoor;
    _winner = null;
    _hasLootedOrFought = false;
    _lastOpenedDoorId = null;
    _pendingCurseId = null;
    _pendingCurseTarget = null;
    _respawnPending[PlayerRole.host] = false;
    _respawnPending[PlayerRole.guest] = false;

    _doorDeck = kMunchkinDoorCards.map((c) => c.id).toList()..shuffle(_random);
    _treasureDeck = kMunchkinTreasureCards.map((c) => c.id).toList()
      ..shuffle(_random);
    _doorDiscard = <String>[];
    _treasureDiscard = <String>[];

    _players[PlayerRole.host] = MunchkinPlayerState(role: PlayerRole.host);
    _players[PlayerRole.guest] = MunchkinPlayerState(role: PlayerRole.guest);

    for (final role in PlayerRole.values) {
      for (var i = 0; i < 4; i++) {
        _drawCardToHand(role, MunchkinDeck.door);
        _drawCardToHand(role, MunchkinDeck.treasure);
      }
    }

    _clearCombatState();
    _log
      ..clear()
      ..add('Игра началась! Каждый получил 4 Двери и 4 Сокровища.');
  }

  @visibleForTesting
  void setupCustomState({
    required MunchkinPlayerState host,
    required MunchkinPlayerState guest,
    List<String>? doorDeckBottomToTop,
    List<String>? treasureDeckBottomToTop,
    List<String>? doorDiscard,
    List<String>? treasureDiscard,
    PlayerRole activePlayer = PlayerRole.host,
    MunchkinPhase phase = MunchkinPhase.kickDoor,
    List<ActiveCombatMonster>? combatMonsters,
    bool hasLootedOrFought = false,
  }) {
    _players[PlayerRole.host] = host;
    _players[PlayerRole.guest] = guest;
    _doorDeck = List<String>.from(
      doorDeckBottomToTop ?? kMunchkinDoorCards.map((c) => c.id),
    );
    _treasureDeck = List<String>.from(
      treasureDeckBottomToTop ?? kMunchkinTreasureCards.map((c) => c.id),
    );
    _doorDiscard = List<String>.from(doorDiscard ?? const <String>[]);
    _treasureDiscard = List<String>.from(treasureDiscard ?? const <String>[]);
    _activePlayer = activePlayer;
    _phase = phase;
    _winner = null;
    _hasLootedOrFought = hasLootedOrFought;
    _pendingCurseId = null;
    _pendingCurseTarget = null;
    _clearCombatState();
    if (combatMonsters != null) {
      _combatMonsters.addAll(combatMonsters);
    }
  }

  void _clearCombatState() {
    _combatMonsters.clear();
    _playerCombatBonus = 0;
    _monsterCombatBonus = 0;
    _charmedTreasures = 0;
    _warriorBerserkUsed = 0;
    _clericTurnUsed = 0;
    _wizardFlightBonus = 0;
    _wizardFlightUsed = 0;
    _halflingRerolledThisCombat = false;
    _opponentPassedIntervention = false;
  }

  String _drawRaw(MunchkinDeck deck) {
    final pile = deck == MunchkinDeck.door ? _doorDeck : _treasureDeck;
    final discard = deck == MunchkinDeck.door ? _doorDiscard : _treasureDiscard;
    if (pile.isEmpty) {
      if (discard.isEmpty) {
        final fallback = deck == MunchkinDeck.door
            ? kMunchkinDoorCards
            : kMunchkinTreasureCards;
        pile.addAll(fallback.map((c) => c.id));
      } else {
        pile.addAll(discard);
        discard.clear();
      }
      pile.shuffle(_random);
    }
    return pile.removeLast();
  }

  void _drawCardToHand(PlayerRole role, MunchkinDeck deck) {
    _players[role]!.hand.add(_drawRaw(deck));
  }

  void _discardCard(String cardId) {
    final def = kMunchkinCardById[cardId];
    if (def == null) return;
    if (def.deck == MunchkinDeck.door) {
      _doorDiscard.add(cardId);
    } else {
      _treasureDiscard.add(cardId);
    }
  }

  void _addLog(String message) {
    _log.add(message);
    if (_log.length > 16) {
      _log.removeAt(0);
    }
  }

  // ==================== РАСЧЁТ БОЕВОЙ СИЛЫ ====================

  int gearBonusFor(PlayerRole role) {
    final p = _players[role]!;
    if (p.cursedNoBonusNextCombat) {
      return 0;
    }
    var sum = 0;
    for (final id in p.equipped) {
      final def = kMunchkinCardById[id];
      if (def == null) continue;
      sum += def.bonus;
      // Доп. бонус шмоток для конкретных рас (например, Шлем-рогач Эльфу)
      for (final race in p.races) {
        sum += def.monsterBonusVsRace[race] ?? 0;
      }
    }
    return sum;
  }

  int playerCombatStrength(PlayerRole role) {
    final p = _players[role]!;
    var total = p.level + gearBonusFor(role);
    if (_phase == MunchkinPhase.combat && role == _activePlayer) {
      total += _playerCombatBonus;
      if (p.genderChangePenaltyTurns > 0 && !p.cursedNoBonusNextCombat) {
        total -= 5;
      }
    }
    return max(1, total);
  }

  int monsterStrength(ActiveCombatMonster monster, PlayerRole playerRole) {
    final def = kMunchkinCardById[monster.monsterId]!;
    final p = _players[playerRole]!;
    var str = def.level;
    for (final enhId in monster.enhancerIds) {
      str += kMunchkinCardById[enhId]?.bonus ?? 0;
    }
    for (final c in p.classes) {
      str += def.monsterBonusVsClass[c] ?? 0;
    }
    for (final r in p.races) {
      str += def.monsterBonusVsRace[r] ?? 0;
    }
    str += def.monsterBonusVsGender[p.gender] ?? 0;
    return max(1, str);
  }

  int totalMonsterStrength() {
    if (_combatMonsters.isEmpty) return 0;
    var sum = _monsterCombatBonus;
    for (final m in _combatMonsters) {
      sum += monsterStrength(m, _activePlayer);
    }
    return max(1, sum);
  }

  bool get isWinningCombat {
    if (_combatMonsters.isEmpty) return false;
    final pStr = playerCombatStrength(_activePlayer);
    final mStr = totalMonsterStrength();
    final isWarrior =
        _players[_activePlayer]!.classes.contains(MunchkinClass.warrior);
    return isWarrior ? pStr >= mStr : pStr > mStr;
  }

  int totalRunAwayModifier(PlayerRole role, ActiveCombatMonster monster) {
    final p = _players[role]!;
    final mDef = kMunchkinCardById[monster.monsterId]!;
    var mod = mDef.runAwayModifier + _wizardFlightBonus;
    if (p.races.contains(MunchkinRace.elf)) mod += 1;
    if (p.chickenCurse) mod -= 1;
    for (final id in p.equipped) {
      mod += kMunchkinCardById[id]?.runAwayModifier ?? 0;
    }
    return mod;
  }

  bool _canEquipGear(MunchkinPlayerState p, MunchkinCardDef def,
      {required bool isCheated}) {
    if (isCheated) return true;
    if (def.allowedGender != null && p.gender != def.allowedGender) {
      return false;
    }
    if (def.allowedClasses.isNotEmpty &&
        !def.allowedClasses.any(p.classes.contains)) {
      return false;
    }
    if (def.forbiddenClasses.any(p.classes.contains)) {
      return false;
    }
    if (def.allowedRaces.isNotEmpty) {
      final hasHuman = p.races.isEmpty || p.hasHalfBreed && p.races.length < 2;
      final matches = def.allowedRaces.any(
        (r) => r == MunchkinRace.human ? hasHuman : p.races.contains(r),
      );
      if (!matches) return false;
    }
    if (def.forbiddenRaces.any(p.races.contains)) {
      return false;
    }

    // Проверка лимита Больших шмоток
    if (def.isBig) {
      final bigCount = p.equipped
          .where((id) =>
              !p.cheatedItemIds.contains(id) &&
              (kMunchkinCardById[id]?.isBig ?? false))
          .length;
      if (bigCount >= p.maxBigItems) {
        return false;
      }
    }

    // Проверка слотов
    switch (def.gearSlot) {
      case GearSlot.none:
        return true;
      case GearSlot.headgear:
      case GearSlot.armor:
      case GearSlot.footgear:
        return !p.equipped.any((id) =>
            !p.cheatedItemIds.contains(id) &&
            kMunchkinCardById[id]?.gearSlot == def.gearSlot);
      case GearSlot.oneHand:
        final usedHands = _countUsedHands(p);
        return usedHands + 1 <= 2;
      case GearSlot.twoHands:
        final usedHands = _countUsedHands(p);
        return usedHands == 0;
    }
  }

  int _countUsedHands(MunchkinPlayerState p) {
    var hands = 0;
    for (final id in p.equipped) {
      if (p.cheatedItemIds.contains(id)) continue;
      final slot = kMunchkinCardById[id]?.gearSlot;
      if (slot == GearSlot.oneHand) hands += 1;
      if (slot == GearSlot.twoHands) hands += 2;
    }
    return hands;
  }

  // ==================== ОБРАБОТКА ДЕЙСТВИЙ ====================

  @override
  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action) {
    if (isGameOver) {
      return const ActionResult.rejected('Партия уже завершена.');
    }

    final kind = action['kind'] as String?;
    if (kind == null) {
      return const ActionResult.rejected('Не указан тип действия.');
    }

    // Сначала обрабатываем ожидание отмены проклятия Кольцом желаний
    if (_pendingCurseId != null) {
      if (kind == 'cancel_curse') {
        return _handleCancelCurse(actor, action);
      }
      if (kind == 'accept_curse') {
        return _handleAcceptCurse(actor);
      }
      return const ActionResult.rejected(
          'Сначала решите судьбу проклятия (принять или отменить Кольцом желаний).');
    }

    switch (kind) {
      case 'kick_door':
        return _handleKickDoor(actor);
      case 'cleric_resurrect':
        return _handleClericResurrect(actor, action);
      case 'loot_room':
        return _handleLootRoom(actor);
      case 'look_for_trouble':
        return _handleLookForTrouble(actor, action);
      case 'end_turn':
        return _handleEndTurn(actor);
      case 'charity_give':
        return _handleCharityGive(actor, action);
      case 'charity_discard':
        return _handleCharityDiscard(actor, action);

      // Бой
      case 'play_oneshot':
        return _handlePlayOneShot(actor, action);
      case 'play_enhancer':
        return _handlePlayEnhancer(actor, action);
      case 'play_wandering_monster':
        return _handleWanderingMonster(actor, action);
      case 'warrior_berserk':
        return _handleWarriorBerserk(actor, action);
      case 'wizard_charm':
        return _handleWizardCharm(actor, action);
      case 'thief_backstab':
        return _handleThiefBackstab(actor, action);
      case 'cleric_turn_undead':
        return _handleClericTurnUndead(actor, action);
      case 'use_special':
        return _handleUseCombatSpecial(actor, action);
      case 'pass_intervention':
        return _handlePassIntervention(actor);
      case 'resolve_combat':
        return _handleResolveCombat(actor);
      case 'attempt_run_away':
        return _handleAttemptRunAway(actor);

      // Смывка
      case 'roll_run_away':
        return _handleRollRunAway(actor, action);
      case 'wizard_flight':
        return _handleWizardFlight(actor, action);
      case 'halfling_reroll':
        return _handleHalflingReroll(actor, action);
      case 'use_loaded_die':
        return _handleUseLoadedDie(actor, action);
      case 'accept_bad_stuff':
        return _handleAcceptBadStuff(actor);

      // Персонаж, шмотки и разовые карты вне/во время игры
      case 'equip_card':
        return _handleEquipCard(actor, action);
      case 'unequip_to_backpack':
        return _handleUnequipToBackpack(actor, action);
      case 'play_class':
        return _handlePlayClass(actor, action);
      case 'discard_class':
        return _handleDiscardClass(actor, action);
      case 'play_race':
        return _handlePlayRace(actor, action);
      case 'discard_race':
        return _handleDiscardRace(actor, action);
      case 'play_super_munchkin':
        return _handlePlaySuperMunchkin(actor, action);
      case 'play_half_breed':
        return _handlePlayHalfBreed(actor, action);
      case 'play_cheat':
        return _handlePlayCheat(actor, action);
      case 'play_curse':
        return _handlePlayCurse(actor, action);
      case 'play_level_up':
        return _handlePlayLevelUp(actor, action);
      case 'play_divine_intervention':
        return _handlePlayDivineIntervention(actor, action);
      case 'play_hidden_stash':
        return _handlePlayHiddenStash(actor, action);
      case 'sell_gear':
        return _handleSellGear(actor, action);
      case 'thief_steal':
        return _handleThiefSteal(actor, action);

      default:
        return ActionResult.rejected('Неизвестное действие: $kind');
    }
  }

  ActionResult _requireActiveTurn(PlayerRole actor) {
    if (actor != _activePlayer) {
      return const ActionResult.rejected('Сейчас ход соперника.');
    }
    return const ActionResult.ok();
  }

  ActionResult _handleKickDoor(PlayerRole actor) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.kickDoor) {
      return const ActionResult.rejected('Дверь в этом ходу уже вышибалась.');
    }

    final doorId = _drawRaw(MunchkinDeck.door);
    final def = kMunchkinCardById[doorId]!;
    _lastOpenedDoorId = doorId;

    if (def.kind == MunchkinCardKind.monster) {
      // Особое правило Амазонки: женщин не бьёт, отдаёт 1 сокровище
      if (doorId == 'd_m_13' &&
          _players[actor]!.gender == MunchkinGender.female) {
        _discardCard(doorId);
        _drawCardToHand(actor, MunchkinDeck.treasure);
        _phase = MunchkinPhase.lootOrTrouble;
        _hasLootedOrFought = true;
        _addLog(
            'Амазонка пропустила женщину и подарила 1 Сокровище втёмную.');
        return const ActionResult.ok();
      }
      _clearCombatState();
      _combatMonsters.add(ActiveCombatMonster(monsterId: doorId));
      _phase = MunchkinPhase.combat;
      _addLog('За дверью монстр: ${def.name} (Ур. ${def.level})!');
      return const ActionResult.ok();
    }

    if (def.kind == MunchkinCardKind.curse) {
      _addLog('За дверью Проклятие: ${def.name}!');
      _triggerCurse(doorId, actor);
      if (_pendingCurseId == null) {
        _phase = MunchkinPhase.lootOrTrouble;
        _hasLootedOrFought = false;
      }
      return const ActionResult.ok();
    }

    _players[actor]!.hand.add(doorId);
    _phase = MunchkinPhase.lootOrTrouble;
    _hasLootedOrFought = false;
    _addLog('Открыта дверь: ${def.name} — карта ушла в руку.');
    return const ActionResult.ok();
  }

  ActionResult _handleClericResurrect(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.kickDoor) {
      return const ActionResult.rejected(
          'Воскрешение доступно только перед вышибанием двери.');
    }
    final p = _players[actor]!;
    if (!p.classes.contains(MunchkinClass.cleric)) {
      return const ActionResult.rejected('Способность доступна только Клирику.');
    }
    if (_doorDiscard.isEmpty) {
      return const ActionResult.rejected('Сброс Дверей пуст.');
    }
    final discardId = action['discardCardId'] as String?;
    if (discardId == null || !p.hand.remove(discardId)) {
      return const ActionResult.rejected('Укажите карту с руки для сброса.');
    }
    _discardCard(discardId);
    final resurrectedId = _doorDiscard.removeLast();
    p.hand.add(resurrectedId);
    _addLog(
        'Клирик воскресил карту «${kMunchkinCardById[resurrectedId]?.name}» из сброса.');
    return const ActionResult.ok();
  }

  ActionResult _handleLootRoom(PlayerRole actor) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.lootOrTrouble || _hasLootedOrFought) {
      return const ActionResult.rejected('Сейчас нельзя чистить нычки.');
    }
    _drawCardToHand(actor, MunchkinDeck.door);
    _hasLootedOrFought = true;
    _addLog('Игрок почистил нычки и взял 1 Дверь втёмную.');
    return const ActionResult.ok();
  }

  ActionResult _handleLookForTrouble(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.lootOrTrouble || _hasLootedOrFought) {
      return const ActionResult.rejected('Сейчас нельзя искать неприятности.');
    }
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null || def.kind != MunchkinCardKind.monster) {
      return const ActionResult.rejected('Нужно выбрать Монстра с руки.');
    }
    if (!_players[actor]!.hand.remove(cardId)) {
      return const ActionResult.rejected('Этой карты нет на руке.');
    }
    _clearCombatState();
    _combatMonsters.add(ActiveCombatMonster(monsterId: cardId!));
    _phase = MunchkinPhase.combat;
    _addLog('Игрок ищет неприятности с монстром ${def.name} (Ур. ${def.level})!');
    return const ActionResult.ok();
  }

  ActionResult _handleEndTurn(PlayerRole actor) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.lootOrTrouble || !_hasLootedOrFought) {
      return const ActionResult.rejected(
          'Сначала почистите нычки, примите бой или завершите смывку.');
    }
    final p = _players[actor]!;
    if (p.hand.length > p.maxHandSize) {
      _phase = MunchkinPhase.charity;
      _addLog(
          'На руке ${p.hand.length} карт при лимите ${p.maxHandSize} — фаза «От щедрот».');
      return const ActionResult.ok();
    }
    _advanceTurn();
    return const ActionResult.ok();
  }

  void _advanceTurn() {
    final prev = _players[_activePlayer]!;
    prev.soldHalfPriceUsedThisTurn = false;
    prev.soldGoldThisTurn = 0;

    _activePlayer = _activePlayer.opposite;
    _phase = MunchkinPhase.kickDoor;
    _hasLootedOrFought = false;
    _lastOpenedDoorId = null;
    _clearCombatState();

    // Если следующий игрок умер в прошлом бою, он возрождается с 4+4 картами
    if (_respawnPending[_activePlayer] == true) {
      _respawnPending[_activePlayer] = false;
      for (var i = 0; i < 4; i++) {
        _drawCardToHand(_activePlayer, MunchkinDeck.door);
        _drawCardToHand(_activePlayer, MunchkinDeck.treasure);
      }
      _addLog('Павший манчкин возродился и получил 4 Двери + 4 Сокровища.');
    }
  }

  ActionResult _handleCharityGive(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.charity) {
      return const ActionResult.rejected('Сейчас не фаза «От щедрот».');
    }
    final p = _players[actor]!;
    final opp = _players[actor.opposite]!;
    if (p.level <= opp.level) {
      return const ActionResult.rejected(
          'Ваш уровень не выше уровня соперника — лишние карты сбрасываются.');
    }
    final cardId = action['cardId'] as String?;
    if (cardId == null || !p.hand.remove(cardId)) {
      return const ActionResult.rejected('Карта не найдена на руке.');
    }
    opp.hand.add(cardId);
    _addLog('От щедрот: карта передана отстающему сопернику.');
    if (p.hand.length <= p.maxHandSize) {
      _advanceTurn();
    }
    return const ActionResult.ok();
  }

  ActionResult _handleCharityDiscard(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.charity) {
      return const ActionResult.rejected('Сейчас не фаза «От щедрот».');
    }
    final p = _players[actor]!;
    final opp = _players[actor.opposite]!;
    if (opp.level < p.level) {
      return const ActionResult.rejected(
          'У соперника меньше уровней — вы обязаны отдавать лишние карты ему.');
    }
    final cardId = action['cardId'] as String?;
    if (cardId == null || !p.hand.remove(cardId)) {
      return const ActionResult.rejected('Карта не найдена на руке.');
    }
    _discardCard(cardId);
    _addLog('От щедрот: лишняя карта сброшена.');
    if (p.hand.length <= p.maxHandSize) {
      _advanceTurn();
    }
    return const ActionResult.ok();
  }

  // ==================== БОЙ И ВМЕШАТЕЛЬСТВА ====================

  String? _removeConsumableOwnedCard(PlayerRole actor, String cardId) {
    final p = _players[actor]!;
    if (p.hand.remove(cardId)) return cardId;
    if (p.backpack.remove(cardId)) return cardId;
    if (p.equipped.remove(cardId)) return cardId;
    return null;
  }

  ActionResult _handlePlayOneShot(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    if (_phase != MunchkinPhase.combat) {
      return const ActionResult.rejected('Разовые зелья играются только в бою.');
    }
    final cardId = action['cardId'] as String?;
    final side = action['side'] as String? ?? 'player';
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null || def.kind != MunchkinCardKind.oneShot) {
      return const ActionResult.rejected('Выберите разовую боевую карту.');
    }
    if (_removeConsumableOwnedCard(actor, cardId!) == null) {
      return const ActionResult.rejected('Этой карты нет у вас.');
    }
    _discardCard(cardId);
    var bonus = def.bonus;
    if (cardId == 't_os_10' &&
        side == 'player' &&
        _combatMonsters.any((m) => kMunchkinCardById[m.monsterId]!.isUndead)) {
      bonus = 5; // Бутыль святой воды даёт +5 против Андеда
    }
    if (side == 'monster') {
      _monsterCombatBonus += bonus;
      _addLog('${def.name} (+$bonus) сыграно за монстра!');
    } else {
      _playerCombatBonus += bonus;
      _addLog('${def.name} (+$bonus) сыграно за игрока!');
    }
    _opponentPassedIntervention = actor != _activePlayer;
    return const ActionResult.ok();
  }

  ActionResult _handlePlayEnhancer(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    if (_phase != MunchkinPhase.combat || _combatMonsters.isEmpty) {
      return const ActionResult.rejected('Усилитель играется только в бою.');
    }
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null || def.kind != MunchkinCardKind.monsterEnhancer) {
      return const ActionResult.rejected('Это не усилитель монстра.');
    }
    final monsterIndex = action['monsterIndex'] as int? ?? 0;
    if (monsterIndex < 0 || monsterIndex >= _combatMonsters.length) {
      return const ActionResult.rejected('Неверный индекс монстра.');
    }
    if (!_players[actor]!.hand.remove(cardId)) {
      return const ActionResult.rejected('Усилителя нет на руке.');
    }
    _combatMonsters[monsterIndex].enhancerIds.add(cardId!);
    _opponentPassedIntervention = actor != _activePlayer;
    _addLog('Монстр усилен картой «${def.name}»!');
    return const ActionResult.ok();
  }

  ActionResult _handleWanderingMonster(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    if (_phase != MunchkinPhase.combat || _combatMonsters.isEmpty) {
      return const ActionResult.rejected(
          'Бродячая тварь играется только во время боя.');
    }
    final wId = action['wanderingCardId'] as String?;
    final mId = action['monsterCardId'] as String?;
    final wDef = wId != null ? kMunchkinCardById[wId] : null;
    final mDef = mId != null ? kMunchkinCardById[mId] : null;
    if (wDef == null ||
        wDef.kind != MunchkinCardKind.wanderingMonster ||
        mDef == null ||
        mDef.kind != MunchkinCardKind.monster) {
      return const ActionResult.rejected(
          'Нужно выбрать карту «Бродячая тварь» и Монстра с руки.');
    }
    final hand = _players[actor]!.hand;
    if (!hand.contains(wId) || !hand.contains(mId)) {
      return const ActionResult.rejected('Нужные карты не найдены на руке.');
    }
    hand.remove(wId);
    hand.remove(mId);
    _discardCard(wId!);
    _combatMonsters.add(ActiveCombatMonster(monsterId: mId!));
    _opponentPassedIntervention = false;
    _addLog('В бой ворвалась Бродячая тварь: ${mDef.name} (Ур. ${mDef.level})!');
    return const ActionResult.ok();
  }

  ActionResult _handleWarriorBerserk(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.combat) {
      return const ActionResult.rejected('Берсерк работает только в бою.');
    }
    final p = _players[actor]!;
    if (!p.classes.contains(MunchkinClass.warrior)) {
      return const ActionResult.rejected('Способность доступна только Воину.');
    }
    if (_warriorBerserkUsed >= 3) {
      return const ActionResult.rejected('Нельзя сбросить более 3 карт за бой.');
    }
    final cardId = action['cardId'] as String?;
    if (cardId == null || !p.hand.remove(cardId)) {
      return const ActionResult.rejected('Укажите карту с руки для сброса.');
    }
    _discardCard(cardId);
    _warriorBerserkUsed += 1;
    _playerCombatBonus += 1;
    _opponentPassedIntervention = false;
    _addLog('Воин впал в берсерк: +1 к силе ($_warriorBerserkUsed/3).');
    return const ActionResult.ok();
  }

  ActionResult _handleWizardCharm(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.combat || _combatMonsters.isEmpty) {
      return const ActionResult.rejected('Усмирение работает только в бою.');
    }
    final p = _players[actor]!;
    if (!p.classes.contains(MunchkinClass.wizard)) {
      return const ActionResult.rejected('Только Волшебник может усмирять.');
    }
    if (p.hand.length < 3) {
      return const ActionResult.rejected(
          'Для усмирения нужно сбросить всю руку (минимум 3 карты).');
    }
    final idx = action['monsterIndex'] as int? ?? 0;
    if (idx < 0 || idx >= _combatMonsters.length) {
      return const ActionResult.rejected('Неверный индекс монстра.');
    }
    for (final c in List<String>.from(p.hand)) {
      _discardCard(c);
    }
    p.hand.clear();

    final removed = _combatMonsters.removeAt(idx);
    final t = _treasuresForMonster(removed);
    _charmedTreasures += t;
    _discardMonsterWithEnhancers(removed);
    _addLog(
        'Волшебник усмирил монстра и забрал $t сокр. (без уровня).');

    if (_combatMonsters.isEmpty) {
      _finishCombatWithCharmedOnly();
    }
    return const ActionResult.ok();
  }

  ActionResult _handleThiefBackstab(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    if (_phase != MunchkinPhase.combat) {
      return const ActionResult.rejected('Подрезание работает только в бою.');
    }
    if (actor == _activePlayer) {
      return const ActionResult.rejected(
          'Нельзя подрезать самого себя в собственном бою.');
    }
    final p = _players[actor]!;
    if (!p.classes.contains(MunchkinClass.thief)) {
      return const ActionResult.rejected('Подрезание доступно только Вору.');
    }
    final cardId = action['cardId'] as String?;
    if (cardId == null || !p.hand.remove(cardId)) {
      return const ActionResult.rejected('Сбросьте 1 карту с руки.');
    }
    _discardCard(cardId);
    _playerCombatBonus -= 2;
    _addLog('Вор подрезал манчкина в бою: -2 к силе игрока!');
    return const ActionResult.ok();
  }

  ActionResult _handleClericTurnUndead(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.combat) {
      return const ActionResult.rejected('Изгнание работает только в бою.');
    }
    final p = _players[actor]!;
    if (!p.classes.contains(MunchkinClass.cleric)) {
      return const ActionResult.rejected('Способность доступна только Клирику.');
    }
    if (!_combatMonsters.any((m) => kMunchkinCardById[m.monsterId]!.isUndead)) {
      return const ActionResult.rejected('В этом бою нет Андедов.');
    }
    if (_clericTurnUsed >= 3) {
      return const ActionResult.rejected('Нельзя сбросить более 3 карт за бой.');
    }
    final cardId = action['cardId'] as String?;
    if (cardId == null || !p.hand.remove(cardId)) {
      return const ActionResult.rejected('Сбросьте 1 карту с руки.');
    }
    _discardCard(cardId);
    _clericTurnUsed += 1;
    _playerCombatBonus += 3;
    _opponentPassedIntervention = false;
    _addLog('Клирик изгоняет Андедов: +3 к силе ($_clericTurnUsed/3).');
    return const ActionResult.ok();
  }

  ActionResult _handleUseCombatSpecial(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    if (_phase != MunchkinPhase.combat || _combatMonsters.isEmpty) {
      return const ActionResult.rejected('Эта карта играется только в бою.');
    }
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null) {
      return const ActionResult.rejected('Карта не найдена.');
    }
    if (_removeConsumableOwnedCard(actor, cardId!) == null) {
      return const ActionResult.rejected('Карты нет у вас.');
    }
    _discardCard(cardId);

    switch (def.specialEffect) {
      case MunchkinSpecialEffect.magicLamp:
      case MunchkinSpecialEffect.polymorphPotion:
        final idx = action['monsterIndex'] as int? ?? 0;
        final safeIdx = idx.clamp(0, _combatMonsters.length - 1);
        final removed = _combatMonsters.removeAt(safeIdx);
        final t = _treasuresForMonster(removed);
        _charmedTreasures += t;
        _discardMonsterWithEnhancers(removed);
        _addLog('${def.name}: монстр убран, остаётся $t сокр. (без уровня).');
        if (_combatMonsters.isEmpty) {
          _finishCombatWithCharmedOnly();
        }
        return const ActionResult.ok();
      case MunchkinSpecialEffect.friendshipPotion:
        for (final m in _combatMonsters) {
          _discardMonsterWithEnhancers(m);
        }
        _clearCombatState();
        _finishAfterCombatWithoutVictory();
        _addLog('Зелье дружбы: бой завершён миром без наград и потерь.');
        return const ActionResult.ok();
      case MunchkinSpecialEffect.transferralPotion:
        if (actor != _activePlayer) {
          return const ActionResult.rejected(
              'Зелье переноса спасает только активного игрока.');
        }
        for (final m in _combatMonsters) {
          _discardMonsterWithEnhancers(m);
        }
        _clearCombatState();
        _finishAfterCombatWithoutVictory();
        _addLog('Зелье переноса: чистый побег без непотребства!');
        return const ActionResult.ok();
      default:
        return const ActionResult.rejected('Нельзя применить в бою.');
    }
  }

  ActionResult _handlePassIntervention(PlayerRole actor) {
    if (_phase != MunchkinPhase.combat) {
      return const ActionResult.rejected('Сейчас нет активного боя.');
    }
    if (actor == _activePlayer) {
      return const ActionResult.rejected(
          'Пропустить вмешательство должен соперник.');
    }
    _opponentPassedIntervention = true;
    _addLog('Соперник не вмешивается в бой.');
    return const ActionResult.ok();
  }

  ActionResult _handleResolveCombat(PlayerRole actor) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.combat || _combatMonsters.isEmpty) {
      return const ActionResult.rejected('Сейчас нет боя.');
    }
    if (!_opponentPassedIntervention) {
      return const ActionResult.rejected(
          'Дождитесь, пока соперник нажмёт «Не мешаю» (или сыграет карту).');
    }
    if (!isWinningCombat) {
      return const ActionResult.rejected(
          'Силы недостаточно для победы — усильтесь или смывайтесь.');
    }

    var levels = 0;
    var treasures = _charmedTreasures;
    for (final m in _combatMonsters) {
      final def = kMunchkinCardById[m.monsterId]!;
      levels += def.levelsGranted;
      treasures += _treasuresForMonster(m);
      if (m.monsterId == 'd_m_01' &&
          _players[actor]!.races.contains(MunchkinRace.elf)) {
        treasures += 1;
      }
      _discardMonsterWithEnhancers(m);
    }

    final p = _players[actor]!;
    p.level = min(10, p.level + levels);
    p.cursedNoBonusNextCombat = false;
    if (p.genderChangePenaltyTurns > 0) {
      p.genderChangePenaltyTurns -= 1;
    }

    for (var i = 0; i < treasures; i++) {
      _drawCardToHand(actor, MunchkinDeck.treasure);
    }

    _clearCombatState();
    _hasLootedOrFought = true;

    if (p.level >= 10) {
      _winner = actor;
      _phase = MunchkinPhase.finished;
      _addLog('ПОБЕДА! Манчкин достиг 10-го уровня в честном бою!');
      return const ActionResult.ok();
    }

    _phase = MunchkinPhase.lootOrTrouble;
    _addLog('Победа в бою! +$levels ур. и $treasures сокр.');
    return const ActionResult.ok();
  }

  int _treasuresForMonster(ActiveCombatMonster m) {
    final def = kMunchkinCardById[m.monsterId]!;
    var total = def.treasures;
    for (final e in m.enhancerIds) {
      total += kMunchkinCardById[e]?.treasures ?? 0;
    }
    return max(1, total);
  }

  void _discardMonsterWithEnhancers(ActiveCombatMonster m) {
    _discardCard(m.monsterId);
    for (final e in m.enhancerIds) {
      _discardCard(e);
    }
  }

  void _finishCombatWithCharmedOnly() {
    final p = _players[_activePlayer]!;
    final treasures = _charmedTreasures;
    for (var i = 0; i < treasures; i++) {
      _drawCardToHand(_activePlayer, MunchkinDeck.treasure);
    }
    p.cursedNoBonusNextCombat = false;
    _clearCombatState();
    _finishAfterCombatWithoutVictory();
  }

  void _finishAfterCombatWithoutVictory() {
    _hasLootedOrFought = true;
    _phase = MunchkinPhase.lootOrTrouble;
  }

  // ==================== СМЫВКА И НЕПОТРЕБСТВО ====================

  ActionResult _handleAttemptRunAway(PlayerRole actor) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.combat || _combatMonsters.isEmpty) {
      return const ActionResult.rejected('Смываться можно только из боя.');
    }
    final p = _players[actor]!;
    var anyPursues = false;
    for (final m in _combatMonsters) {
      final def = kMunchkinCardById[m.monsterId]!;
      final pursues = p.level >= def.pursueMinLevel ||
          (m.monsterId == 'd_m_31' && p.races.contains(MunchkinRace.elf));
      if (!pursues) {
        m.runAwayRolled = true;
        m.runAwaySucceeded = true;
        m.resolved = true;
      } else {
        anyPursues = true;
      }
    }

    if (!anyPursues) {
      for (final m in _combatMonsters) {
        _discardMonsterWithEnhancers(m);
      }
      _clearCombatState();
      _finishAfterCombatWithoutVictory();
      _addLog('Монстры не преследуют новичков — благополучный уход.');
      return const ActionResult.ok();
    }

    _phase = MunchkinPhase.runAway;
    _addLog('Начата смывка от монстров!');
    return const ActionResult.ok();
  }

  ActiveCombatMonster? _currentRunAwayMonster() {
    for (final m in _combatMonsters) {
      if (!m.resolved) return m;
    }
    return null;
  }

  ActionResult _handleWizardFlight(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.runAway) {
      return const ActionResult.rejected('Полёт доступен только при смывке.');
    }
    final p = _players[actor]!;
    if (!p.classes.contains(MunchkinClass.wizard)) {
      return const ActionResult.rejected('Полёт доступен только Волшебнику.');
    }
    if (_wizardFlightUsed >= 3) {
      return const ActionResult.rejected('Нельзя сбросить более 3 карт.');
    }
    final cardId = action['cardId'] as String?;
    if (cardId == null || !p.hand.remove(cardId)) {
      return const ActionResult.rejected('Укажите карту с руки.');
    }
    _discardCard(cardId);
    _wizardFlightUsed += 1;
    _wizardFlightBonus += 1;
    _addLog('Волшебник получил +1 к смывке ($_wizardFlightUsed/3).');
    return const ActionResult.ok();
  }

  ActionResult _handleRollRunAway(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.runAway) {
      return const ActionResult.rejected('Сейчас не фаза смывки.');
    }
    final m = _currentRunAwayMonster();
    if (m == null) {
      _completeRunAwayPhase();
      return const ActionResult.ok();
    }
    if (m.runAwayRolled) {
      return const ActionResult.rejected(
          'Бросок уже сделан — примите результат, перебросьте или примените Загруженный кубик.');
    }

    final roll = (action['forcedRoll'] as int?) ?? (1 + _random.nextInt(6));
    _evaluateRunAwayRoll(actor, m, roll);
    return const ActionResult.ok();
  }

  void _evaluateRunAwayRoll(
      PlayerRole actor, ActiveCombatMonster m, int baseRoll) {
    final mod = totalRunAwayModifier(actor, m);
    m.lastRoll = baseRoll;
    m.runAwayRolled = true;
    m.runAwaySucceeded = (baseRoll + mod) >= 5;
    _addLog(
        'Бросок смывки от «${kMunchkinCardById[m.monsterId]?.name}»: $baseRoll ${mod >= 0 ? '+$mod' : mod} (${m.runAwaySucceeded ? 'УСПЕХ!' : 'ПРОВАЛ'}).');

    if (m.runAwaySucceeded) {
      m.resolved = true;
      _advanceRunAwayQueue();
      return;
    }

    // Если нет ни переброса Хафлинга, ни Загруженного кубика — сразу непотребство
    final p = _players[actor]!;
    final canHalflingReroll =
        p.races.contains(MunchkinRace.halfling) &&
        !_halflingRerolledThisCombat &&
        p.hand.isNotEmpty;
    final hasLoadedDie =
        p.hand.contains('t_sp_04') || p.backpack.contains('t_sp_04');
    if (!canHalflingReroll && !hasLoadedDie) {
      _applyBadStuff(actor, kMunchkinCardById[m.monsterId]!);
      m.resolved = true;
      _advanceRunAwayQueue();
    }
  }

  ActionResult _handleHalflingReroll(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.runAway) {
      return const ActionResult.rejected('Переброс доступен только при смывке.');
    }
    final p = _players[actor]!;
    if (!p.races.contains(MunchkinRace.halfling) || _halflingRerolledThisCombat) {
      return const ActionResult.rejected('Переброс Хафлинга недоступен.');
    }
    final m = _currentRunAwayMonster();
    if (m == null || !m.runAwayRolled || m.runAwaySucceeded) {
      return const ActionResult.rejected('Нет проваленной смывки для переброса.');
    }
    final cardId = action['cardId'] as String?;
    if (cardId == null || !p.hand.remove(cardId)) {
      return const ActionResult.rejected('Сбросьте 1 карту с руки.');
    }
    _discardCard(cardId);
    _halflingRerolledThisCombat = true;
    m.runAwayRolled = false;
    final roll = (action['forcedRoll'] as int?) ?? (1 + _random.nextInt(6));
    _evaluateRunAwayRoll(actor, m, roll);
    return const ActionResult.ok();
  }

  ActionResult _handleUseLoadedDie(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    if (_phase != MunchkinPhase.runAway) {
      return const ActionResult.rejected(
          'Загруженный кубик в этой фазе ставит 6 на смывку.');
    }
    final m = _currentRunAwayMonster();
    if (m == null) {
      return const ActionResult.rejected('Нет активного броска.');
    }
    if (_removeConsumableOwnedCard(actor, 't_sp_04') == null) {
      return const ActionResult.rejected('У вас нет «Загруженного кубика».');
    }
    _discardCard('t_sp_04');
    _addLog('Загруженный кубик выставил грань 6!');
    _evaluateRunAwayRoll(actor, m, 6);
    return const ActionResult.ok();
  }

  ActionResult _handleAcceptBadStuff(PlayerRole actor) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase != MunchkinPhase.runAway) {
      return const ActionResult.rejected('Сейчас не фаза смывки.');
    }
    final m = _currentRunAwayMonster();
    if (m == null || !m.runAwayRolled || m.runAwaySucceeded) {
      return const ActionResult.rejected('Нечего подтверждать.');
    }
    _applyBadStuff(actor, kMunchkinCardById[m.monsterId]!);
    m.resolved = true;
    _advanceRunAwayQueue();
    return const ActionResult.ok();
  }

  void _advanceRunAwayQueue() {
    if (_currentRunAwayMonster() == null) {
      _completeRunAwayPhase();
    }
  }

  void _completeRunAwayPhase() {
    for (final m in _combatMonsters) {
      _discardMonsterWithEnhancers(m);
    }
    final p = _players[_activePlayer]!;
    p.cursedNoBonusNextCombat = false;
    if (p.genderChangePenaltyTurns > 0) {
      p.genderChangePenaltyTurns -= 1;
    }
    _clearCombatState();
    _finishAfterCombatWithoutVictory();
  }

  void _applyBadStuff(PlayerRole victim, MunchkinCardDef monster) {
    final p = _players[victim]!;
    _addLog('Непотребство от «${monster.name}»: ${monster.badStuffText}');
    switch (monster.badStuffKind) {
      case BadStuffKind.none:
        break;
      case BadStuffKind.loseLevel:
        p.level = max(1, p.level - 1);
      case BadStuffKind.loseTwoLevels:
        p.level = max(1, p.level - 2);
      case BadStuffKind.loseHeadgear:
        _removeGearBySlot(p, GearSlot.headgear);
      case BadStuffKind.loseArmor:
        _removeGearBySlot(p, GearSlot.armor);
      case BadStuffKind.loseFootgear:
        _removeGearBySlot(p, GearSlot.footgear);
      case BadStuffKind.loseSmallGear:
        _removeFirstGearMatching(p, (c) => !c.isBig);
      case BadStuffKind.loseBestGear:
        _removeBestGear(p);
      case BadStuffKind.loseAllGear:
        for (final id in List<String>.from(p.equipped)) {
          _discardCard(id);
        }
        p.equipped.clear();
        p.cheatedItemIds.clear();
      case BadStuffKind.loseHand:
        for (final id in p.hand) {
          _discardCard(id);
        }
        p.hand.clear();
      case BadStuffKind.discardTwo:
        for (var i = 0; i < 2 && p.hand.isNotEmpty; i++) {
          _discardCard(p.hand.removeLast());
        }
      case BadStuffKind.loseClass:
        if (p.classes.isNotEmpty) {
          p.classes.removeLast();
          p.hasSuperMunchkin = false;
        } else {
          p.level = max(1, p.level - 1);
        }
      case BadStuffKind.loseRace:
        if (p.races.isNotEmpty) {
          p.races.removeLast();
          p.hasHalfBreed = false;
        } else {
          p.level = max(1, p.level - 1);
        }
      case BadStuffKind.death:
        _applyPlayerDeath(victim);
    }
  }

  void _applyPlayerDeath(PlayerRole victim) {
    final p = _players[victim]!;
    final opp = _players[victim.opposite]!;
    final allBelongings = <String>[
      ...p.equipped,
      ...p.backpack,
      ...p.hand,
    ];
    p.equipped.clear();
    p.backpack.clear();
    p.hand.clear();
    p.cheatedItemIds.clear();

    if (allBelongings.isNotEmpty) {
      // Мародёрство: живой соперник забирает самую дорогую шмотку/карту
      allBelongings.sort((a, b) {
        final ga = kMunchkinCardById[a]?.gold ?? 0;
        final gb = kMunchkinCardById[b]?.gold ?? 0;
        return gb.compareTo(ga);
      });
      final lootedId = allBelongings.removeAt(0);
      opp.hand.add(lootedId);
      for (final rest in allBelongings) {
        _discardCard(rest);
      }
      _addLog(
          'СМЕРТЬ! Соперник забрал трофей «${kMunchkinCardById[lootedId]?.name}».');
    } else {
      _addLog('СМЕРТЬ! Манчкин потерял все пожитки и возродится в свой ход.');
    }
    _respawnPending[victim] = true;
  }

  void _removeGearBySlot(MunchkinPlayerState p, GearSlot slot) {
    final idx = p.equipped
        .indexWhere((id) => kMunchkinCardById[id]?.gearSlot == slot);
    if (idx != -1) {
      final id = p.equipped.removeAt(idx);
      p.cheatedItemIds.remove(id);
      _discardCard(id);
    } else {
      p.level = max(1, p.level - 1);
    }
  }

  void _removeFirstGearMatching(
    MunchkinPlayerState p,
    bool Function(MunchkinCardDef) test,
  ) {
    final eqIdx = p.equipped.indexWhere((id) => test(kMunchkinCardById[id]!));
    if (eqIdx != -1) {
      final id = p.equipped.removeAt(eqIdx);
      p.cheatedItemIds.remove(id);
      _discardCard(id);
      return;
    }
    final bpIdx = p.backpack.indexWhere((id) => test(kMunchkinCardById[id]!));
    if (bpIdx != -1) {
      final id = p.backpack.removeAt(bpIdx);
      _discardCard(id);
    }
  }

  void _removeBestGear(MunchkinPlayerState p) {
    if (p.equipped.isEmpty) return;
    p.equipped.sort((a, b) => (kMunchkinCardById[b]?.bonus ?? 0)
        .compareTo(kMunchkinCardById[a]?.bonus ?? 0));
    final best = p.equipped.removeAt(0);
    p.cheatedItemIds.remove(best);
    _discardCard(best);
  }

  // ==================== ПРОКЛЯТИЯ И КОЛЬЦО ЖЕЛАНИЙ ====================

  void _triggerCurse(String curseId, PlayerRole target) {
    final p = _players[target]!;
    final hasRing =
        p.hand.contains('t_sp_02') || p.hand.contains('t_sp_03') ||
        p.backpack.contains('t_sp_02') || p.backpack.contains('t_sp_03');
    if (hasRing) {
      _pendingCurseId = curseId;
      _pendingCurseTarget = target;
      _addLog(
          'Проклятие нацелено на игрока — можно отменить Кольцом желаний!');
      return;
    }
    _applyCurseEffect(curseId, target);
    _discardCard(curseId);
  }

  ActionResult _handleCancelCurse(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    if (actor != _pendingCurseTarget) {
      return const ActionResult.rejected(
          'Отменить проклятие Кольцом желаний должен его адресат.');
    }
    final ringId = action['ringCardId'] as String?;
    if (ringId != 't_sp_02' && ringId != 't_sp_03') {
      return const ActionResult.rejected('Укажите Кольцо желаний.');
    }
    if (_removeConsumableOwnedCard(actor, ringId!) == null) {
      return const ActionResult.rejected('У вас нет Кольца желаний.');
    }
    _discardCard(ringId);
    _discardCard(_pendingCurseId!);
    _pendingCurseId = null;
    _pendingCurseTarget = null;
    if (_phase == MunchkinPhase.kickDoor) {
      _phase = MunchkinPhase.lootOrTrouble;
      _hasLootedOrFought = false;
    }
    _addLog('Кольцо желаний отменило Проклятие!');
    return const ActionResult.ok();
  }

  ActionResult _handleAcceptCurse(PlayerRole actor) {
    if (actor != _pendingCurseTarget) {
      return const ActionResult.rejected('Подтвердить должен адресат проклятия.');
    }
    final curseId = _pendingCurseId!;
    _pendingCurseId = null;
    _pendingCurseTarget = null;
    _applyCurseEffect(curseId, actor);
    _discardCard(curseId);
    if (_phase == MunchkinPhase.kickDoor) {
      _phase = MunchkinPhase.lootOrTrouble;
      _hasLootedOrFought = false;
    }
    return const ActionResult.ok();
  }

  void _applyCurseEffect(String curseId, PlayerRole target) {
    final p = _players[target]!;
    final def = kMunchkinCardById[curseId]!;
    _addLog('Применено проклятие «${def.name}»!');
    switch (def.specialEffect) {
      case MunchkinSpecialEffect.changeGender:
        p.gender = p.gender.flipped;
        p.genderChangePenaltyTurns = 1;
      case MunchkinSpecialEffect.chickenOnHead:
        p.chickenCurse = true;
      case MunchkinSpecialEffect.duckOfDoom:
        p.level = max(1, p.level - 2);
      case MunchkinSpecialEffect.loseClass:
        if (p.classes.isNotEmpty) {
          p.classes.removeLast();
          p.hasSuperMunchkin = false;
        } else {
          p.level = max(1, p.level - 1);
        }
      case MunchkinSpecialEffect.loseRace:
        if (p.races.isNotEmpty) {
          p.races.removeLast();
          p.hasHalfBreed = false;
        } else {
          p.level = max(1, p.level - 1);
        }
      case MunchkinSpecialEffect.loseHeadgear:
        _removeGearBySlot(p, GearSlot.headgear);
      case MunchkinSpecialEffect.loseArmor:
        _removeGearBySlot(p, GearSlot.armor);
      case MunchkinSpecialEffect.loseFootgear:
        _removeGearBySlot(p, GearSlot.footgear);
      case MunchkinSpecialEffect.loseSmallGear:
        _removeFirstGearMatching(p, (c) => !c.isBig);
      case MunchkinSpecialEffect.loseBigGear:
        _removeFirstGearMatching(p, (c) => c.isBig);
      case MunchkinSpecialEffect.loseLevel:
        p.level = max(1, p.level - 1);
      case MunchkinSpecialEffect.incomeTax:
        if (p.equipped.isNotEmpty) {
          _removeBestGear(p);
        } else {
          p.level = max(1, p.level - 1);
        }
      case MunchkinSpecialEffect.cursedMirror:
        p.cursedNoBonusNextCombat = true;
      case MunchkinSpecialEffect.holeInPocket:
        for (var i = 0; i < 2 && p.hand.isNotEmpty; i++) {
          _discardCard(p.hand.removeLast());
        }
      case MunchkinSpecialEffect.clumsyCurse:
        if (p.equipped.isNotEmpty) {
          final id = p.equipped.removeLast();
          p.cheatedItemIds.remove(id);
          p.backpack.add(id);
        }
      case MunchkinSpecialEffect.generosityAttack:
        if (p.hand.isNotEmpty) {
          p.hand.sort((a, b) => (kMunchkinCardById[a]?.gold ?? 0)
              .compareTo(kMunchkinCardById[b]?.gold ?? 0));
          _players[target.opposite]!.hand.add(p.hand.removeAt(0));
        }
      default:
        break;
    }
  }

  // ==================== ШМОТКИ, КЛАССЫ, РАСЫ И ПРОДАЖА ====================

  ActionResult _handleEquipCard(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase == MunchkinPhase.combat || _phase == MunchkinPhase.runAway) {
      return const ActionResult.rejected(
          'Менять экипировку во время боя и смывки нельзя.');
    }
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null || def.kind != MunchkinCardKind.gear) {
      return const ActionResult.rejected('Надеть можно только Шмотку.');
    }
    final p = _players[actor]!;
    final fromHand = p.hand.contains(cardId);
    final fromBackpack = p.backpack.contains(cardId);
    if (!fromHand && !fromBackpack) {
      return const ActionResult.rejected('Шмотки нет ни на руке, ни в рюкзаке.');
    }

    final toBackpack = action['toBackpack'] as bool? ?? false;
    if (toBackpack) {
      if (fromHand) {
        if (def.isBig) {
          final bigTotal = <String>[...p.equipped, ...p.backpack]
              .where((id) =>
                  !p.cheatedItemIds.contains(id) &&
                  (kMunchkinCardById[id]?.isBig ?? false))
              .length;
          if (bigTotal >= p.maxBigItems) {
            return const ActionResult.rejected(
                'Нельзя нести больше 1 Большой шмотки (кроме Дварфа).');
          }
        }
        p.hand.remove(cardId);
        p.backpack.add(cardId!);
        _addLog('${def.name} убрано в рюкзак.');
      }
      return const ActionResult.ok();
    }

    final cheated = p.cheatedItemIds.contains(cardId);
    if (!_canEquipGear(p, def, isCheated: cheated)) {
      return const ActionResult.rejected(
          'Слот занят, превышен лимит Больших шмоток или не подходят Класс/Раса/Пол.');
    }
    if (fromHand) p.hand.remove(cardId);
    if (fromBackpack) p.backpack.remove(cardId);
    p.equipped.add(cardId!);
    _addLog('Надето: ${def.name} (+${def.bonus}).');
    return const ActionResult.ok();
  }

  ActionResult _handleUnequipToBackpack(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase == MunchkinPhase.combat || _phase == MunchkinPhase.runAway) {
      return const ActionResult.rejected('Нельзя снимать шмотки в бою.');
    }
    final cardId = action['cardId'] as String?;
    final p = _players[actor]!;
    if (cardId == null || !p.equipped.remove(cardId)) {
      return const ActionResult.rejected('Шмотка не надета.');
    }
    p.backpack.add(cardId);
    _addLog('${kMunchkinCardById[cardId]?.name} снято в рюкзак.');
    return const ActionResult.ok();
  }

  ActionResult _handlePlayClass(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null ||
        def.kind != MunchkinCardKind.playerClass ||
        def.classValue == null) {
      return const ActionResult.rejected('Выберите карту Класса.');
    }
    final p = _players[actor]!;
    if (!p.hand.contains(cardId)) {
      return const ActionResult.rejected('Карты нет на руке.');
    }
    final cls = def.classValue!;
    if (p.classes.contains(cls)) {
      return const ActionResult.rejected('У вас уже есть этот Класс.');
    }
    p.hand.remove(cardId);
    if (p.classes.length >= p.maxClasses) {
      p.classes.removeLast();
    }
    p.classes.add(cls);
    _discardCard(cardId!);
    _addLog('Принят новый Класс: ${cls.ruLabel}.');
    return const ActionResult.ok();
  }

  ActionResult _handleDiscardClass(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    final p = _players[actor]!;
    if (p.classes.isEmpty) {
      return const ActionResult.rejected('У вас нет Класса.');
    }
    final idx = action['index'] as int? ?? 0;
    p.classes.removeAt(idx.clamp(0, p.classes.length - 1));
    if (p.classes.isEmpty) p.hasSuperMunchkin = false;
    return const ActionResult.ok();
  }

  ActionResult _handlePlayRace(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null ||
        def.kind != MunchkinCardKind.race ||
        def.raceValue == null) {
      return const ActionResult.rejected('Выберите карту Расы.');
    }
    final p = _players[actor]!;
    if (!p.hand.contains(cardId)) {
      return const ActionResult.rejected('Карты нет на руке.');
    }
    final race = def.raceValue!;
    if (p.races.contains(race)) {
      return const ActionResult.rejected('У вас уже есть эта Раса.');
    }
    p.hand.remove(cardId);
    if (p.races.length >= p.maxRaces) {
      p.races.removeLast();
    }
    p.races.add(race);
    _discardCard(cardId!);
    _addLog('Принята новая Раса: ${race.ruLabel}.');
    return const ActionResult.ok();
  }

  ActionResult _handleDiscardRace(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    final p = _players[actor]!;
    if (p.races.isEmpty) {
      return const ActionResult.rejected('Вы уже Человек.');
    }
    final idx = action['index'] as int? ?? 0;
    p.races.removeAt(idx.clamp(0, p.races.length - 1));
    if (p.races.isEmpty) p.hasHalfBreed = false;
    return const ActionResult.ok();
  }

  ActionResult _handlePlaySuperMunchkin(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null || def.kind != MunchkinCardKind.superMunchkin) {
      return const ActionResult.rejected('Это не Суперманчкин.');
    }
    final p = _players[actor]!;
    if (p.classes.isEmpty) {
      return const ActionResult.rejected(
          'Нужен хотя бы 1 Класс для Суперманчкина.');
    }
    if (!p.hand.remove(cardId)) {
      return const ActionResult.rejected('Карты нет на руке.');
    }
    p.hasSuperMunchkin = true;
    _discardCard(cardId!);
    _addLog('Активирован Суперманчкин (можно 2 Класса)!');
    return const ActionResult.ok();
  }

  ActionResult _handlePlayHalfBreed(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null || def.kind != MunchkinCardKind.halfBreed) {
      return const ActionResult.rejected('Это не Полукровка.');
    }
    final p = _players[actor]!;
    if (p.races.isEmpty) {
      return const ActionResult.rejected('Нужна хотя бы 1 Раса для Полукровки.');
    }
    if (!p.hand.remove(cardId)) {
      return const ActionResult.rejected('Карты нет на руке.');
    }
    p.hasHalfBreed = true;
    _discardCard(cardId!);
    _addLog('Активирована Полукровка (можно 2 Расы)!');
    return const ActionResult.ok();
  }

  ActionResult _handlePlayCheat(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    final p = _players[actor]!;
    final cheatId = action['cheatCardId'] as String? ?? 'd_sp_cheat';
    final targetId = action['targetCardId'] as String?;
    if (!p.hand.contains(cheatId)) {
      return const ActionResult.rejected('На руке нет карты «Чит!».');
    }
    final targetDef = targetId != null ? kMunchkinCardById[targetId] : null;
    if (targetDef == null || targetDef.kind != MunchkinCardKind.gear) {
      return const ActionResult.rejected('Чит крепится только к Шмотке.');
    }
    final owned = p.hand.contains(targetId) ||
        p.backpack.contains(targetId) ||
        p.equipped.contains(targetId);
    if (!owned) {
      return const ActionResult.rejected('Указанной шмотки у вас нет.');
    }
    p.hand.remove(cheatId);
    _discardCard(cheatId);
    p.cheatedItemIds.add(targetId!);
    if (p.hand.remove(targetId) || p.backpack.remove(targetId)) {
      p.equipped.add(targetId);
    }
    _addLog('ЧИТ! Шмотка «${targetDef.name}» надета без ограничений!');
    return const ActionResult.ok();
  }

  ActionResult _handlePlayCurse(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null || def.kind != MunchkinCardKind.curse) {
      return const ActionResult.rejected('Это не Проклятие.');
    }
    final p = _players[actor]!;
    if (!p.hand.remove(cardId)) {
      return const ActionResult.rejected('Проклятия нет на руке.');
    }
    final target = actor.opposite;
    _triggerCurse(cardId!, target);
    return const ActionResult.ok();
  }

  ActionResult _handlePlayLevelUp(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final cardId = action['cardId'] as String?;
    final def = cardId != null ? kMunchkinCardById[cardId] : null;
    if (def == null || def.kind != MunchkinCardKind.levelUp) {
      return const ActionResult.rejected('Это не карта «Получи уровень».');
    }
    final p = _players[actor]!;
    if (p.level >= 9) {
      return const ActionResult.rejected(
          'Картой «Получи уровень» нельзя получить победный 10-й уровень!');
    }
    if (!p.hand.remove(cardId)) {
      return const ActionResult.rejected('Карты нет на руке.');
    }
    _discardCard(cardId!);
    p.level += 1;
    _addLog('${def.name}: +1 уровень (теперь ${p.level}).');
    return const ActionResult.ok();
  }

  ActionResult _handlePlayDivineIntervention(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final cardId = action['cardId'] as String? ?? 'd_sp_divine';
    final def = kMunchkinCardById[cardId];
    if (def == null || def.kind != MunchkinCardKind.divineIntervention) {
      return const ActionResult.rejected('Это не Божественное вмешательство.');
    }
    final p = _players[actor]!;
    if (!p.hand.remove(cardId)) {
      return const ActionResult.rejected('Карты нет на руке.');
    }
    _discardCard(cardId);
    for (final role in PlayerRole.values) {
      final pl = _players[role]!;
      if (pl.classes.contains(MunchkinClass.cleric)) {
        pl.level = min(10, pl.level + 1);
      }
    }
    _addLog('Божественное вмешательство! Все Клирики получили +1 уровень!');

    final hostWon = _players[PlayerRole.host]!.level >= 10;
    final guestWon = _players[PlayerRole.guest]!.level >= 10;
    if (hostWon && guestWon) {
      _winner = actor;
      _phase = MunchkinPhase.finished;
    } else if (hostWon) {
      _winner = PlayerRole.host;
      _phase = MunchkinPhase.finished;
    } else if (guestWon) {
      _winner = PlayerRole.guest;
      _phase = MunchkinPhase.finished;
    }
    return const ActionResult.ok();
  }

  ActionResult _handlePlayHiddenStash(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase == MunchkinPhase.combat || _phase == MunchkinPhase.runAway) {
      return const ActionResult.rejected(
          'Спрятанная заначка открывается вне боя.');
    }
    final cardId = action['cardId'] as String? ?? 't_sp_08';
    if (cardId != 't_sp_08' || _removeConsumableOwnedCard(actor, cardId) == null) {
      return const ActionResult.rejected('У вас нет «Спрятанной заначки».');
    }
    _discardCard(cardId);
    _drawCardToHand(actor, MunchkinDeck.treasure);
    _drawCardToHand(actor, MunchkinDeck.treasure);
    _addLog('Открыта Спрятанная заначка: +2 Сокровища в руку!');
    return const ActionResult.ok();
  }

  ActionResult _handleSellGear(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase == MunchkinPhase.combat || _phase == MunchkinPhase.runAway) {
      return const ActionResult.rejected('Нельзя торговать во время боя.');
    }
    final rawIds = (action['cardIds'] as List<dynamic>?)?.cast<String>() ??
        const <String>[];
    if (rawIds.isEmpty) {
      return const ActionResult.rejected('Выберите шмотки для продажи.');
    }
    final p = _players[actor]!;
    if (p.level >= 9) {
      return const ActionResult.rejected(
          'Продажей шмоток нельзя получить 10-й уровень!');
    }

    var goldSum = 0;
    var usedHalf = p.soldHalfPriceUsedThisTurn;
    final isHalfling = p.races.contains(MunchkinRace.halfling);

    for (final id in rawIds) {
      final owned = p.hand.contains(id) ||
          p.backpack.contains(id) ||
          p.equipped.contains(id);
      final def = kMunchkinCardById[id];
      if (!owned || def == null || def.gold <= 0) {
        return const ActionResult.rejected(
            'Можно продавать только свои шмотки с ценой > 0.');
      }
      if (isHalfling && !usedHalf) {
        goldSum += def.gold * 2;
        usedHalf = true;
      } else {
        goldSum += def.gold;
      }
    }

    final projectedGold = p.soldGoldThisTurn + goldSum;
    final levelsGained = projectedGold ~/ 1000;
    if (levelsGained == 0) {
      return const ActionResult.rejected(
          'Для покупки уровня нужно суммарно не менее 1000 золотых.');
    }
    if (p.level + levelsGained >= 10) {
      return const ActionResult.rejected(
          'Продажей шмоток нельзя достичь победного 10-го уровня!');
    }

    for (final id in rawIds) {
      p.hand.remove(id);
      p.backpack.remove(id);
      p.equipped.remove(id);
      p.cheatedItemIds.remove(id);
      _discardCard(id);
    }
    p.soldHalfPriceUsedThisTurn = usedHalf;
    p.soldGoldThisTurn = projectedGold % 1000;
    p.level += levelsGained;
    _addLog('Продажа на $goldSum з.: +$levelsGained ур.!');
    return const ActionResult.ok();
  }

  ActionResult _handleThiefSteal(
    PlayerRole actor,
    Map<String, dynamic> action,
  ) {
    final turnCheck = _requireActiveTurn(actor);
    if (!turnCheck.ok) return turnCheck;
    if (_phase == MunchkinPhase.combat || _phase == MunchkinPhase.runAway) {
      return const ActionResult.rejected('Воровать в открытом бою нельзя.');
    }
    final p = _players[actor]!;
    if (!p.classes.contains(MunchkinClass.thief)) {
      return const ActionResult.rejected('Кража доступна только Вору.');
    }
    final discardId = action['discardCardId'] as String?;
    final targetId = action['targetCardId'] as String?;
    final opp = _players[actor.opposite]!;
    final targetInEq = targetId != null && opp.equipped.contains(targetId);
    final targetInBp = targetId != null && opp.backpack.contains(targetId);
    final targetDef = targetId != null ? kMunchkinCardById[targetId] : null;
    if (targetDef == null || targetDef.isBig || (!targetInEq && !targetInBp)) {
      return const ActionResult.rejected(
          'Украсть можно только мелкую открытую шмотку соперника.');
    }
    if (discardId == null || !p.hand.remove(discardId)) {
      return const ActionResult.rejected('Сбросьте 1 карту с руки.');
    }
    _discardCard(discardId);

    final roll = (action['forcedRoll'] as int?) ?? (1 + _random.nextInt(6));
    if (roll >= 4) {
      opp.equipped.remove(targetId);
      opp.backpack.remove(targetId);
      opp.cheatedItemIds.remove(targetId);
      p.backpack.add(targetId);
      _addLog('Вор выбросил $roll и украл «${targetDef.name}»!');
    } else {
      p.level = max(1, p.level - 1);
      _addLog('Кража провалилась ($roll): Вор потерял 1 уровень.');
    }
    return const ActionResult.ok();
  }

  @override
  void applyDrawAgreement() {}

  @override
  void applyResign(PlayerRole actor) {
    _winner = actor.opposite;
    _phase = MunchkinPhase.finished;
  }

  // ==================== СЕРИАЛИЗАЦИЯ И ПРИВАТНОСТЬ ====================

  Map<String, dynamic> _serializePublicPlayer(MunchkinPlayerState p) {
    return <String, dynamic>{
      'role': p.role.name,
      'level': p.level,
      'gearBonus': gearBonusFor(p.role),
      'strength': playerCombatStrength(p.role),
      'gender': p.gender.name,
      'genderRu': p.gender.ruLabel,
      'genderShort': p.gender.shortLabel,
      'classes': p.classes.map((c) => c.name).toList(),
      'classesRu': p.classLabel,
      'hasSuperMunchkin': p.hasSuperMunchkin,
      'races': p.races.map((r) => r.name).toList(),
      'racesRu': p.raceLabel,
      'hasHalfBreed': p.hasHalfBreed,
      'equipped': List<String>.from(p.equipped),
      'backpack': List<String>.from(p.backpack),
      'cheatedItemIds': p.cheatedItemIds.toList(),
      'handCount': p.hand.length,
      'maxHandSize': p.maxHandSize,
      'chickenCurse': p.chickenCurse,
      'cursedNoBonusNextCombat': p.cursedNoBonusNextCombat,
    };
  }

  @override
  Map<String, dynamic> serializeForRole(PlayerRole viewer) {
    final myState = _players[viewer]!;
    final oppState = _players[viewer.opposite]!;
    final isMyTurn = _activePlayer == viewer && !isGameOver;

    final currentRunAway = _currentRunAwayMonster();
    final canRunAwayHalflingReroll = _phase == MunchkinPhase.runAway &&
        isMyTurn &&
        currentRunAway != null &&
        currentRunAway.runAwayRolled &&
        !currentRunAway.runAwaySucceeded &&
        myState.races.contains(MunchkinRace.halfling) &&
        !_halflingRerolledThisCombat &&
        myState.hand.isNotEmpty;

    return <String, dynamic>{
      'game': 'munchkin',
      'phase': _phase.name,
      'phaseRu': _phase.ruLabel,
      'isGameOver': isGameOver,
      'winner': _winner?.name,
      'activePlayer': _activePlayer.name,
      'isMyTurn': isMyTurn,
      'viewer': viewer.name,
      'hasLootedOrFought': _hasLootedOrFought,
      'lastOpenedDoorId': _lastOpenedDoorId,
      'doorDeckCount': _doorDeck.length,
      'doorDiscardCount': _doorDiscard.length,
      'doorDiscardTopId': _doorDiscard.isNotEmpty ? _doorDiscard.last : null,
      'treasureDeckCount': _treasureDeck.length,
      'treasureDiscardCount': _treasureDiscard.length,
      'myHand': List<String>.from(myState.hand), // ТОЛЬКО своя рука
      'me': _serializePublicPlayer(myState),
      'opponent': _serializePublicPlayer(oppState), // Без oppState.hand!
      'combat': <String, dynamic>{
        'monsters': _combatMonsters
            .map((m) => <String, dynamic>{
                  'monsterId': m.monsterId,
                  'enhancerIds': List<String>.from(m.enhancerIds),
                  'strength': monsterStrength(m, _activePlayer),
                  'treasures': _treasuresForMonster(m),
                  'resolved': m.resolved,
                  'runAwayRolled': m.runAwayRolled,
                  'runAwaySucceeded': m.runAwaySucceeded,
                  'lastRoll': m.lastRoll,
                })
            .toList(),
        'playerStrength':
            _combatMonsters.isNotEmpty ? playerCombatStrength(_activePlayer) : 0,
        'monsterStrength': totalMonsterStrength(),
        'playerBonus': _playerCombatBonus,
        'monsterBonus': _monsterCombatBonus,
        'isWinning': isWinningCombat,
        'opponentPassedIntervention': _opponentPassedIntervention,
        'canResolveCombat':
            isMyTurn && _opponentPassedIntervention && isWinningCombat,
        'canHalflingReroll': canRunAwayHalflingReroll,
        'wizardFlightBonus': _wizardFlightBonus,
      },
      'pendingCurseId': _pendingCurseId,
      'pendingCurseForMe': _pendingCurseTarget == viewer,
      'log': List<String>.from(_log),
      'statusText': _buildStatusText(viewer),
    };
  }

  String _buildStatusText(PlayerRole viewer) {
    if (_winner != null) {
      return _winner == viewer
          ? 'Победа! Вы достигли 10-го уровня!'
          : 'Поражение — соперник достиг 10-го уровня.';
    }
    if (_pendingCurseId != null) {
      final cName = kMunchkinCardById[_pendingCurseId!]?.name ?? 'Проклятие';
      return _pendingCurseTarget == viewer
          ? 'На вас летит «$cName»! Отмените Кольцом или примите.'
          : 'Соперник решает, отменить ли «$cName»...';
    }
    final myTurn = _activePlayer == viewer;
    switch (_phase) {
      case MunchkinPhase.kickDoor:
        return myTurn ? 'Ваш ход: вышибите Дверь' : 'Ход соперника: вышибает Дверь';
      case MunchkinPhase.lootOrTrouble:
        if (!myTurn) return 'Ход соперника: подготовка в подземелье';
        return _hasLootedOrFought
            ? 'Улучшите экипировку или завершите ход'
            : 'Ищите неприятности с монстром или чистите нычки';
      case MunchkinPhase.combat:
        final winStr = isWinningCombat ? 'Побеждаете!' : 'Проигрываете';
        return myTurn
            ? 'Бой ($winStr): усильтесь, победите или смывайтесь'
            : 'Бой соперника ($winStr): подкиньте зелье или нажмите «Не мешаю»';
      case MunchkinPhase.runAway:
        return myTurn ? 'Смывка: бросьте кубик на побег!' : 'Соперник смывается...';
      case MunchkinPhase.charity:
        return myTurn
            ? 'От щедрот: сократите руку до лимита'
            : 'Соперник раздаёт лишние карты...';
      case MunchkinPhase.finished:
        return 'Партия завершена';
    }
  }
}
