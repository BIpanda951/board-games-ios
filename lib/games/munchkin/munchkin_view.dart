import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/card_hand_widget.dart';
import 'munchkin_card_widget.dart';
import 'munchkin_cards_treasures.dart';
import 'munchkin_models.dart';

/// Полный 2D-интерфейс «Манчкина» в стиле «Дурак Онлайн» (цветной и E-Ink).
class MunchkinView extends StatelessWidget {
  const MunchkinView({
    super.key,
    required this.snapshot,
    required this.eInkMode,
    required this.myName,
    required this.opponentName,
    required this.onAction,
  });

  final Map<String, dynamic> snapshot;
  final bool eInkMode;
  final String myName;
  final String opponentName;
  final void Function(Map<String, dynamic>) onAction;

  @override
  Widget build(BuildContext context) {
    final phase = snapshot['phase'] as String? ?? 'kickDoor';
    final isMyTurn = snapshot['isMyTurn'] as bool? ?? false;
    final hasLootedOrFought = snapshot['hasLootedOrFought'] as bool? ?? false;
    final statusText = snapshot['statusText'] as String? ?? '';
    final doorCount = snapshot['doorDeckCount'] as int? ?? 0;
    final treasureCount = snapshot['treasureDeckCount'] as int? ?? 0;

    final me = (snapshot['me'] as Map<dynamic, dynamic>?)
            ?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final opp = (snapshot['opponent'] as Map<dynamic, dynamic>?)
            ?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final combat = (snapshot['combat'] as Map<dynamic, dynamic>?)
            ?.cast<String, dynamic>() ??
        const <String, dynamic>{};

    final myHand =
        (snapshot['myHand'] as List<dynamic>?)?.cast<String>() ?? const <String>[];
    final combatMonsters = (combat['monsters'] as List<dynamic>?)
            ?.map((e) => (e as Map<dynamic, dynamic>).cast<String, dynamic>())
            .toList() ??
        const <Map<String, dynamic>>[];

    final pendingCurseId = snapshot['pendingCurseId'] as String?;
    final pendingCurseForMe = snapshot['pendingCurseForMe'] as bool? ?? false;
    final logLines =
        (snapshot['log'] as List<dynamic>?)?.cast<String>() ?? const <String>[];

    final tableBg = eInkMode ? Colors.white : AppTheme.cardTableGreen;

    return Container(
      color: tableBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compactHeight = constraints.maxHeight < 680;
          final handCardH = compactHeight ? 112.0 : 132.0;
          final handCardW = compactHeight ? 82.0 : 94.0;

          return Column(
            children: <Widget>[
              // 1. Верхняя панель соперника
              _PlayerSummaryBar(
                name: opponentName,
                playerData: opp,
                isActiveTurn: !isMyTurn,
                eInkMode: eInkMode,
                isOpponent: true,
                onInspectGear: () => _showGearDialog(
                  context: context,
                  title: 'Экипировка: $opponentName',
                  equippedIds:
                      (opp['equipped'] as List<dynamic>?)?.cast<String>() ??
                          const <String>[],
                  backpackIds:
                      (opp['backpack'] as List<dynamic>?)?.cast<String>() ??
                          const <String>[],
                  isMine: false,
                  phase: phase,
                  isMyTurn: isMyTurn,
                  myHand: myHand,
                  myClasses:
                      (me['classes'] as List<dynamic>?)?.cast<String>() ??
                          const <String>[],
                ),
              ),

              // 2. Центральный стол
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Container(
                    decoration: BoxDecoration(
                      color: eInkMode
                          ? Colors.white
                          : Colors.black.withAlpha(32),
                      borderRadius: BorderRadius.circular(eInkMode ? 4 : 12),
                      border: Border.all(
                        color: eInkMode ? Colors.black : Colors.white24,
                        width: eInkMode ? 2 : 1,
                      ),
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        // Статус + стопки Двери и Сокровища
                        Row(
                          children: <Widget>[
                            _DeckPileBadge(
                              title: 'Двери',
                              count: doorCount,
                              eInkMode: eInkMode,
                              isDoor: true,
                            ),
                            const SizedBox(width: 8),
                            _DeckPileBadge(
                              title: 'Сокр.',
                              count: treasureCount,
                              eInkMode: eInkMode,
                              isDoor: false,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: eInkMode
                                      ? Colors.white
                                      : Colors.black.withAlpha(70),
                                  borderRadius:
                                      BorderRadius.circular(eInkMode ? 4 : 8),
                                  border: Border.all(
                                    color: eInkMode
                                        ? Colors.black
                                        : Colors.white24,
                                    width: eInkMode ? 1.5 : 1,
                                  ),
                                ),
                                child: Text(
                                  statusText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: eInkMode
                                        ? Colors.black
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Центральная зона: Проклятие / Бой / События
                        Expanded(
                          child: Center(
                            child: SingleChildScrollView(
                              child: _buildCenterArena(
                                context: context,
                                phase: phase,
                                isMyTurn: isMyTurn,
                                hasLootedOrFought: hasLootedOrFought,
                                pendingCurseId: pendingCurseId,
                                pendingCurseForMe: pendingCurseForMe,
                                combat: combat,
                                combatMonsters: combatMonsters,
                                myHand: myHand,
                                me: me,
                                logLines: logLines,
                              ),
                            ),
                          ),
                        ),

                        // Кнопки фазовых действий
                        _buildPhaseButtons(
                          context: context,
                          phase: phase,
                          isMyTurn: isMyTurn,
                          hasLootedOrFought: hasLootedOrFought,
                          pendingCurseId: pendingCurseId,
                          pendingCurseForMe: pendingCurseForMe,
                          combat: combat,
                          combatMonsters: combatMonsters,
                          myHand: myHand,
                          me: me,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 3. Панель моего персонажа + экипировка/рюкзак/продажа
              _PlayerSummaryBar(
                name: myName,
                playerData: me,
                isActiveTurn: isMyTurn,
                eInkMode: eInkMode,
                isOpponent: false,
                onInspectGear: () => _showGearDialog(
                  context: context,
                  title: 'Экипировка: $myName',
                  equippedIds:
                      (me['equipped'] as List<dynamic>?)?.cast<String>() ??
                          const <String>[],
                  backpackIds:
                      (me['backpack'] as List<dynamic>?)?.cast<String>() ??
                          const <String>[],
                  isMine: true,
                  phase: phase,
                  isMyTurn: isMyTurn,
                  myHand: myHand,
                  myClasses:
                      (me['classes'] as List<dynamic>?)?.cast<String>() ??
                          const <String>[],
                ),
                onSellPressed: isMyTurn &&
                        phase != 'combat' &&
                        phase != 'runAway' &&
                        phase != 'finished'
                    ? () => _showSellDialog(context, me, myHand)
                    : null,
              ),

              // 4. Рука игрока
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: myHand.isEmpty
                    ? SizedBox(
                        height: handCardH,
                        child: Center(
                          child: Text(
                            'На руке нет карт',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: eInkMode ? Colors.black : Colors.white70,
                            ),
                          ),
                        ),
                      )
                    : CardHandWidget(
                        itemCount: myHand.length,
                        cardWidth: handCardW,
                        cardHeight: handCardH,
                        eInkMode: eInkMode,
                        itemBuilder: (context, index) {
                          final cardId = myHand[index];
                          final card = kMunchkinCardById[cardId]!;
                          return MunchkinCardThumbnail(
                            card: card,
                            eInkMode: eInkMode,
                            width: handCardW,
                            height: handCardH,
                            onTap: () => _openHandCardModal(
                              context: context,
                              card: card,
                              phase: phase,
                              isMyTurn: isMyTurn,
                              hasLootedOrFought: hasLootedOrFought,
                              myHand: myHand,
                              me: me,
                              opp: opp,
                              combatMonsters: combatMonsters,
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCenterArena({
    required BuildContext context,
    required String phase,
    required bool isMyTurn,
    required bool hasLootedOrFought,
    required String? pendingCurseId,
    required bool pendingCurseForMe,
    required Map<String, dynamic> combat,
    required List<Map<String, dynamic>> combatMonsters,
    required List<String> myHand,
    required Map<String, dynamic> me,
    required List<String> logLines,
  }) {
    if (pendingCurseId != null) {
      final curse = kMunchkinCardById[pendingCurseId];
      if (curse != null) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            MunchkinCardThumbnail(
              card: curse,
              eInkMode: eInkMode,
              width: 104,
              height: 142,
              onTap: () => showMunchkinCardModal(
                context: context,
                card: curse,
                eInkMode: eInkMode,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              pendingCurseForMe
                  ? 'Можно отменить Кольцом желаний!'
                  : 'Соперник выбирает реакцию на проклятие',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: eInkMode ? Colors.black : Colors.white,
              ),
            ),
          ],
        );
      }
    }

    if ((phase == 'combat' || phase == 'runAway') && combatMonsters.isNotEmpty) {
      final pStr = combat['playerStrength'] as int? ?? 1;
      final mStr = combat['monsterStrength'] as int? ?? 1;
      final isWinning = combat['isWinning'] as bool? ?? false;

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: eInkMode
                  ? Colors.white
                  : (isWinning ? const Color(0xFF166534) : const Color(0xFF991B1B)),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: eInkMode ? Colors.black : Colors.white54,
                width: 2,
              ),
            ),
            child: Text(
              'Сила: $pStr  vs  Монстры: $mStr',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: eInkMode ? Colors.black : Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: <Widget>[
              for (final m in combatMonsters)
                _buildCombatMonsterTile(context, m),
            ],
          ),
        ],
      );
    }

    // Журнал последних событий
    final recent = logLines.length > 4
        ? logLines.sublist(logLines.length - 4)
        : logLines;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final line in recent)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              '• $line',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: eInkMode ? Colors.black : Colors.white.withAlpha(235),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCombatMonsterTile(
    BuildContext context,
    Map<String, dynamic> monsterData,
  ) {
    final monsterId = monsterData['monsterId'] as String;
    final card = kMunchkinCardById[monsterId]!;
    final strength = monsterData['strength'] as int? ?? card.level;
    final treasures = monsterData['treasures'] as int? ?? card.treasures;
    final enhancers =
        (monsterData['enhancerIds'] as List<dynamic>?)?.cast<String>() ??
            const <String>[];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        MunchkinCardThumbnail(
          card: card,
          eInkMode: eInkMode,
          width: 102,
          height: 138,
          highlightText: 'Сила $strength • $treasuresс.',
          onTap: () => showMunchkinCardModal(
            context: context,
            card: card,
            eInkMode: eInkMode,
          ),
        ),
        if (enhancers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              enhancers
                  .map((id) => kMunchkinCardById[id]?.name ?? id)
                  .join(', '),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: eInkMode ? Colors.black : Colors.amberAccent,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPhaseButtons({
    required BuildContext context,
    required String phase,
    required bool isMyTurn,
    required bool hasLootedOrFought,
    required String? pendingCurseId,
    required bool pendingCurseForMe,
    required Map<String, dynamic> combat,
    required List<Map<String, dynamic>> combatMonsters,
    required List<String> myHand,
    required Map<String, dynamic> me,
  }) {
    final buttons = <Widget>[];
    final myClasses =
        (me['classes'] as List<dynamic>?)?.cast<String>() ?? const <String>[];

    if (pendingCurseId != null && pendingCurseForMe) {
      final ringId = myHand.contains('t_sp_02')
          ? 't_sp_02'
          : (myHand.contains('t_sp_03') ? 't_sp_03' : null);
      if (ringId != null) {
        buttons.add(FilledButton(
          onPressed: () => onAction(<String, dynamic>{
            'kind': 'cancel_curse',
            'ringCardId': ringId,
          }),
          child: const Text('Отменить Кольцом'),
        ));
      }
      buttons.add(OutlinedButton(
        onPressed: () => onAction(<String, dynamic>{'kind': 'accept_curse'}),
        child: const Text('Принять проклятие'),
      ));
    } else if (phase == 'kickDoor' && isMyTurn) {
      buttons.add(FilledButton(
        onPressed: () => onAction(<String, dynamic>{'kind': 'kick_door'}),
        child: const Text('Вышибить Дверь'),
      ));
      final discardTop = snapshot['doorDiscardTopId'] as String?;
      if (myClasses.contains('cleric') &&
          discardTop != null &&
          myHand.isNotEmpty) {
        buttons.add(OutlinedButton(
          onPressed: () => onAction(<String, dynamic>{
            'kind': 'cleric_resurrect',
            'discardCardId': myHand.first,
          }),
          child: const Text('Воскрешение (Клирик)'),
        ));
      }
    } else if (phase == 'lootOrTrouble' && isMyTurn) {
      if (!hasLootedOrFought) {
        buttons.add(FilledButton(
          onPressed: () => onAction(<String, dynamic>{'kind': 'loot_room'}),
          child: const Text('Чистить нычки (Дверь)'),
        ));
      } else {
        buttons.add(FilledButton(
          onPressed: () => onAction(<String, dynamic>{'kind': 'end_turn'}),
          child: const Text('Закончить ход'),
        ));
      }
    } else if (phase == 'combat') {
      final canResolve = combat['canResolveCombat'] as bool? ?? false;
      final opponentPassed =
          combat['opponentPassedIntervention'] as bool? ?? false;

      if (!isMyTurn && !opponentPassed) {
        buttons.add(FilledButton(
          onPressed: () =>
              onAction(<String, dynamic>{'kind': 'pass_intervention'}),
          child: const Text('Не мешаю'),
        ));
      }
      if (!isMyTurn && myClasses.contains('thief') && myHand.isNotEmpty) {
        buttons.add(OutlinedButton(
          onPressed: () => onAction(<String, dynamic>{
            'kind': 'thief_backstab',
            'cardId': myHand.first,
          }),
          child: const Text('Подрезать (-2)'),
        ));
      }
      if (isMyTurn) {
        if (canResolve) {
          buttons.add(FilledButton(
            onPressed: () =>
                onAction(<String, dynamic>{'kind': 'resolve_combat'}),
            child: const Text('Победить и забрать награду'),
          ));
        }
        buttons.add(OutlinedButton(
          onPressed: () =>
              onAction(<String, dynamic>{'kind': 'attempt_run_away'}),
          child: const Text('Смыться'),
        ));
        if (myClasses.contains('wizard') && myHand.length >= 3) {
          buttons.add(OutlinedButton(
            onPressed: () => onAction(<String, dynamic>{'kind': 'wizard_charm'}),
            child: const Text('Усмирить (Волш.)'),
          ));
        }
      }
    } else if (phase == 'runAway' && isMyTurn) {
      final hasPendingRoll = combatMonsters
          .any((m) => !(m['resolved'] as bool) && (m['runAwayRolled'] as bool));
      if (!hasPendingRoll) {
        buttons.add(FilledButton(
          onPressed: () =>
              onAction(<String, dynamic>{'kind': 'roll_run_away'}),
          child: const Text('Бросить кубик смывки'),
        ));
      } else {
        if (combat['canHalflingReroll'] as bool? ?? false) {
          buttons.add(FilledButton(
            onPressed: () => onAction(<String, dynamic>{
              'kind': 'halfling_reroll',
              'cardId': myHand.first,
            }),
            child: const Text('Перебросить (Хафл.)'),
          ));
        }
        if (myHand.contains('t_sp_04')) {
          buttons.add(FilledButton(
            onPressed: () =>
                onAction(<String, dynamic>{'kind': 'use_loaded_die'}),
            child: const Text('Загр. кубик (6)'),
          ));
        }
        buttons.add(OutlinedButton(
          onPressed: () =>
              onAction(<String, dynamic>{'kind': 'accept_bad_stuff'}),
          child: const Text('Принять непотребство'),
        ));
      }
    }

    if (buttons.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: buttons,
      ),
    );
  }

  void _openHandCardModal({
    required BuildContext context,
    required MunchkinCardDef card,
    required String phase,
    required bool isMyTurn,
    required bool hasLootedOrFought,
    required List<String> myHand,
    required Map<String, dynamic> me,
    required Map<String, dynamic> opp,
    required List<Map<String, dynamic>> combatMonsters,
  }) {
    final actions = <MunchkinModalAction>[];
    final myLevel = me['level'] as int? ?? 1;
    final oppLevel = opp['level'] as int? ?? 1;
    final myClasses =
        (me['classes'] as List<dynamic>?)?.cast<String>() ?? const <String>[];

    if (phase == 'charity' && isMyTurn) {
      if (oppLevel < myLevel) {
        actions.add(MunchkinModalAction(
          label: 'Отдать сопернику (От щедрот)',
          isPrimary: true,
          onPressed: () => onAction(<String, dynamic>{
            'kind': 'charity_give',
            'cardId': card.id,
          }),
        ));
      } else {
        actions.add(MunchkinModalAction(
          label: 'Сбросить (От щедрот)',
          isPrimary: true,
          onPressed: () => onAction(<String, dynamic>{
            'kind': 'charity_discard',
            'cardId': card.id,
          }),
        ));
      }
    } else {
      switch (card.kind) {
        case MunchkinCardKind.monster:
          if (isMyTurn && phase == 'lootOrTrouble' && !hasLootedOrFought) {
            actions.add(MunchkinModalAction(
              label: 'Искать неприятности',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'look_for_trouble',
                'cardId': card.id,
              }),
            ));
          }
        case MunchkinCardKind.gear:
          if (isMyTurn && phase != 'combat' && phase != 'runAway') {
            actions.add(MunchkinModalAction(
              label: 'Надеть',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'equip_card',
                'cardId': card.id,
              }),
            ));
            actions.add(MunchkinModalAction(
              label: 'В рюкзак',
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'equip_card',
                'cardId': card.id,
                'toBackpack': true,
              }),
            ));
          }
        case MunchkinCardKind.playerClass:
          if (isMyTurn) {
            actions.add(MunchkinModalAction(
              label: 'Принять Класс',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_class',
                'cardId': card.id,
              }),
            ));
          }
        case MunchkinCardKind.race:
          if (isMyTurn) {
            actions.add(MunchkinModalAction(
              label: 'Принять Расу',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_race',
                'cardId': card.id,
              }),
            ));
          }
        case MunchkinCardKind.superMunchkin:
          if (isMyTurn) {
            actions.add(MunchkinModalAction(
              label: 'Сыграть Суперманчкина',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_super_munchkin',
                'cardId': card.id,
              }),
            ));
          }
        case MunchkinCardKind.halfBreed:
          if (isMyTurn) {
            actions.add(MunchkinModalAction(
              label: 'Сыграть Полукровку',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_half_breed',
                'cardId': card.id,
              }),
            ));
          }
        case MunchkinCardKind.levelUp:
          if (myLevel < 9) {
            actions.add(MunchkinModalAction(
              label: 'Получить +1 уровень',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_level_up',
                'cardId': card.id,
              }),
            ));
          }
        case MunchkinCardKind.divineIntervention:
          actions.add(MunchkinModalAction(
            label: 'Сыграть (+1 Клирикам)',
            isPrimary: true,
            onPressed: () => onAction(<String, dynamic>{
              'kind': 'play_divine_intervention',
              'cardId': card.id,
            }),
          ));
        case MunchkinCardKind.curse:
          actions.add(MunchkinModalAction(
            label: 'Наслать на соперника',
            isPrimary: true,
            onPressed: () => onAction(<String, dynamic>{
              'kind': 'play_curse',
              'cardId': card.id,
            }),
          ));
        case MunchkinCardKind.oneShot:
          if (phase == 'combat') {
            actions.add(MunchkinModalAction(
              label: 'За игрока (+${card.bonus})',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_oneshot',
                'cardId': card.id,
                'side': 'player',
              }),
            ));
            actions.add(MunchkinModalAction(
              label: 'За монстра (+${card.bonus})',
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_oneshot',
                'cardId': card.id,
                'side': 'monster',
              }),
            ));
          }
        case MunchkinCardKind.monsterEnhancer:
          if (phase == 'combat' && combatMonsters.isNotEmpty) {
            actions.add(MunchkinModalAction(
              label: 'Усилить монстра',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_enhancer',
                'cardId': card.id,
                'monsterIndex': 0,
              }),
            ));
          }
        case MunchkinCardKind.wanderingMonster:
          final firstMonster = myHand.cast<String?>().firstWhere(
                (id) => kMunchkinCardById[id]?.kind == MunchkinCardKind.monster,
                orElse: () => null,
              );
          if (phase == 'combat' && firstMonster != null) {
            actions.add(MunchkinModalAction(
              label: 'Подкинуть монстра',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_wandering_monster',
                'wanderingCardId': card.id,
                'monsterCardId': firstMonster,
              }),
            ));
          }
        case MunchkinCardKind.cheat:
          final targetGear = myHand.cast<String?>().firstWhere(
                (id) => kMunchkinCardById[id]?.kind == MunchkinCardKind.gear,
                orElse: () => null,
              );
          if (isMyTurn && targetGear != null) {
            actions.add(MunchkinModalAction(
              label: 'Прикрепить Чит к шмотке',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_cheat',
                'cheatCardId': card.id,
                'targetCardId': targetGear,
              }),
            ));
          }
        case MunchkinCardKind.specialTreasure:
          if (card.specialEffect == MunchkinSpecialEffect.hiddenStash &&
              isMyTurn &&
              phase != 'combat') {
            actions.add(MunchkinModalAction(
              label: 'Взять 2 Сокровища',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'play_hidden_stash',
                'cardId': card.id,
              }),
            ));
          } else if (phase == 'combat' &&
              (card.specialEffect == MunchkinSpecialEffect.magicLamp ||
                  card.specialEffect == MunchkinSpecialEffect.polymorphPotion ||
                  card.specialEffect == MunchkinSpecialEffect.friendshipPotion ||
                  card.specialEffect == MunchkinSpecialEffect.transferralPotion)) {
            actions.add(MunchkinModalAction(
              label: 'Применить в бою',
              isPrimary: true,
              onPressed: () => onAction(<String, dynamic>{
                'kind': 'use_special',
                'cardId': card.id,
              }),
            ));
          }
      }

      if (phase == 'combat' && isMyTurn) {
        if (myClasses.contains('warrior')) {
          actions.add(MunchkinModalAction(
            label: 'Берсерк: сбросить (+1)',
            onPressed: () => onAction(<String, dynamic>{
              'kind': 'warrior_berserk',
              'cardId': card.id,
            }),
          ));
        }
        if (myClasses.contains('cleric') &&
            combatMonsters.any(
              (m) => kMunchkinCardById[m['monsterId']]?.isUndead ?? false,
            )) {
          actions.add(MunchkinModalAction(
            label: 'Изгнать андеда: сбросить (+3)',
            onPressed: () => onAction(<String, dynamic>{
              'kind': 'cleric_turn_undead',
              'cardId': card.id,
            }),
          ));
        }
      }
    }

    showMunchkinCardModal(
      context: context,
      card: card,
      eInkMode: eInkMode,
      actions: actions,
    );
  }

  void _showGearDialog({
    required BuildContext context,
    required String title,
    required List<String> equippedIds,
    required List<String> backpackIds,
    required bool isMine,
    required String phase,
    required bool isMyTurn,
    required List<String> myHand,
    required List<String> myClasses,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: eInkMode ? Colors.white : const Color(0xFFFFFBF2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(eInkMode ? 4 : 12),
            side: const BorderSide(color: Colors.black, width: 2),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text('Надето:', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  if (equippedIds.isEmpty)
                    const Text('Ничего не надето')
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final id in equippedIds)
                          MunchkinCardThumbnail(
                            card: kMunchkinCardById[id]!,
                            eInkMode: eInkMode,
                            width: 88,
                            height: 122,
                            onTap: () {
                              Navigator.of(dialogCtx).pop();
                              final c = kMunchkinCardById[id]!;
                              final actions = <MunchkinModalAction>[];
                              if (isMine &&
                                  isMyTurn &&
                                  phase != 'combat' &&
                                  phase != 'runAway') {
                                actions.add(MunchkinModalAction(
                                  label: 'Снять в рюкзак',
                                  onPressed: () => onAction(<String, dynamic>{
                                    'kind': 'unequip_to_backpack',
                                    'cardId': id,
                                  }),
                                ));
                              } else if (!isMine &&
                                  isMyTurn &&
                                  myClasses.contains('thief') &&
                                  myHand.isNotEmpty &&
                                  !c.isBig) {
                                actions.add(MunchkinModalAction(
                                  label: 'Украсть (Вор, 4+)',
                                  isPrimary: true,
                                  onPressed: () => onAction(<String, dynamic>{
                                    'kind': 'thief_steal',
                                    'discardCardId': myHand.first,
                                    'targetCardId': id,
                                  }),
                                ));
                              }
                              showMunchkinCardModal(
                                context: context,
                                card: c,
                                eInkMode: eInkMode,
                                actions: actions,
                              );
                            },
                          ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  const Text('В рюкзаке:',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  if (backpackIds.isEmpty)
                    const Text('Рюкзак пуст')
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final id in backpackIds)
                          MunchkinCardThumbnail(
                            card: kMunchkinCardById[id]!,
                            eInkMode: eInkMode,
                            width: 88,
                            height: 122,
                            onTap: () {
                              Navigator.of(dialogCtx).pop();
                              final c = kMunchkinCardById[id]!;
                              final actions = <MunchkinModalAction>[];
                              if (isMine &&
                                  isMyTurn &&
                                  phase != 'combat' &&
                                  phase != 'runAway' &&
                                  c.kind == MunchkinCardKind.gear) {
                                actions.add(MunchkinModalAction(
                                  label: 'Надеть',
                                  isPrimary: true,
                                  onPressed: () => onAction(<String, dynamic>{
                                    'kind': 'equip_card',
                                    'cardId': id,
                                  }),
                                ));
                              }
                              showMunchkinCardModal(
                                context: context,
                                card: c,
                                eInkMode: eInkMode,
                                actions: actions,
                              );
                            },
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Закрыть'),
            ),
          ],
        );
      },
    );
  }

  void _showSellDialog(
    BuildContext context,
    Map<String, dynamic> me,
    List<String> myHand,
  ) {
    final equipped =
        (me['equipped'] as List<dynamic>?)?.cast<String>() ?? const <String>[];
    final backpack =
        (me['backpack'] as List<dynamic>?)?.cast<String>() ?? const <String>[];
    final candidates = <String>[
      ...myHand,
      ...backpack,
      ...equipped,
    ].where((id) => (kMunchkinCardById[id]?.gold ?? 0) > 0).toList();

    final selected = <String>{};
    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            final totalGold = selected.fold<int>(
              0,
              (acc, id) => acc + (kMunchkinCardById[id]?.gold ?? 0),
            );
            return AlertDialog(
              backgroundColor: eInkMode ? Colors.white : const Color(0xFFFFFBF2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(eInkMode ? 4 : 12),
                side: const BorderSide(color: Colors.black, width: 2),
              ),
              title: Text('Продажа шмоток ($totalGold з.)'),
              content: SizedBox(
                width: 340,
                height: 260,
                child: candidates.isEmpty
                    ? const Center(child: Text('Нет шмоток с ценой для продажи.'))
                    : ListView.builder(
                        itemCount: candidates.length,
                        itemBuilder: (c, i) {
                          final id = candidates[i];
                          final card = kMunchkinCardById[id]!;
                          return CheckboxListTile(
                            value: selected.contains(id),
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  selected.add(id);
                                } else {
                                  selected.remove(id);
                                }
                              });
                            },
                            title: Text(card.name),
                            subtitle: Text('${card.gold} з.'),
                          );
                        },
                      ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Отмена'),
                ),
                FilledButton(
                  onPressed: selected.isEmpty
                      ? null
                      : () {
                          Navigator.of(dialogCtx).pop();
                          onAction(<String, dynamic>{
                            'kind': 'sell_gear',
                            'cardIds': selected.toList(),
                          });
                        },
                  child: const Text('Продать'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _PlayerSummaryBar extends StatelessWidget {
  const _PlayerSummaryBar({
    required this.name,
    required this.playerData,
    required this.isActiveTurn,
    required this.eInkMode,
    required this.isOpponent,
    required this.onInspectGear,
    this.onSellPressed,
  });

  final String name;
  final Map<String, dynamic> playerData;
  final bool isActiveTurn;
  final bool eInkMode;
  final bool isOpponent;
  final VoidCallback onInspectGear;
  final VoidCallback? onSellPressed;

  @override
  Widget build(BuildContext context) {
    final level = playerData['level'] as int? ?? 1;
    final strength = playerData['strength'] as int? ?? 1;
    final gearBonus = playerData['gearBonus'] as int? ?? 0;
    final genderShort = playerData['genderShort'] as String? ?? 'М';
    final racesRu = playerData['racesRu'] as String? ?? 'Человек';
    final classesRu = playerData['classesRu'] as String? ?? 'Без класса';
    final eqCount =
        (playerData['equipped'] as List<dynamic>?)?.length ?? 0;
    final bpCount =
        (playerData['backpack'] as List<dynamic>?)?.length ?? 0;
    final handCount = playerData['handCount'] as int? ?? 0;

    final bg = eInkMode
        ? (isActiveTurn ? Colors.black : Colors.white)
        : (isActiveTurn ? const Color(0xFF103F25) : const Color(0xFF14492C));
    final fg = eInkMode
        ? (isActiveTurn ? Colors.white : Colors.black)
        : Colors.white;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: isOpponent
              ? BorderSide.none
              : BorderSide(color: eInkMode ? Colors.black : Colors.white24, width: 1.5),
          bottom: isOpponent
              ? BorderSide(color: eInkMode ? Colors.black : Colors.white24, width: 1.5)
              : BorderSide.none,
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '$name ($genderShort) • $racesRu • $classesRu',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                Text(
                  'Ур. $level/10 • Сила $strength (шмот +$gearBonus)${isOpponent ? ' • Карт: $handCount' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fg.withAlpha(220),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: onInspectGear,
            style: OutlinedButton.styleFrom(
              foregroundColor: fg,
              side: BorderSide(color: fg, width: 1.2),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: const Size(0, 32),
            ),
            child: Text(
              'Шмот $eqCount/$bpCount',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          if (onSellPressed != null) ...<Widget>[
            const SizedBox(width: 6),
            OutlinedButton(
              onPressed: onSellPressed,
              style: OutlinedButton.styleFrom(
                foregroundColor: fg,
                side: BorderSide(color: fg, width: 1.2),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(0, 32),
              ),
              child: const Text(
                'Продать',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DeckPileBadge extends StatelessWidget {
  const _DeckPileBadge({
    required this.title,
    required this.count,
    required this.eInkMode,
    required this.isDoor,
  });

  final String title;
  final int count;
  final bool eInkMode;
  final bool isDoor;

  @override
  Widget build(BuildContext context) {
    final bg = eInkMode
        ? Colors.white
        : (isDoor ? const Color(0xFF794822) : const Color(0xFFB57C16));
    final fg = eInkMode ? Colors.black : Colors.white;
    return Container(
      width: 58,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(eInkMode ? 4 : 6),
        border: Border.all(
          color: eInkMode ? Colors.black : Colors.white54,
          width: eInkMode ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
