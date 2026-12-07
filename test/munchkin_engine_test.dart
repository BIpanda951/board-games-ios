import 'dart:math';

import 'package:board_games/core/models/player_role.dart';
import 'package:board_games/games/munchkin/munchkin_cards_doors.dart';
import 'package:board_games/games/munchkin/munchkin_cards_treasures.dart';
import 'package:board_games/games/munchkin/munchkin_engine.dart';
import 'package:board_games/games/munchkin/munchkin_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Munchkin 168 Cards Registry', () {
    test('Точное количество: 95 Дверей + 73 Сокровища = 168 уникальных карт', () {
      expect(kMunchkinDoorCards.length, 95);
      expect(kMunchkinTreasureCards.length, 73);
      expect(kMunchkinCardById.length, 168);

      final ids = <String>{
        for (final c in kMunchkinDoorCards) c.id,
        for (final c in kMunchkinTreasureCards) c.id,
      };
      expect(ids.length, 168);
    });
  });

  group('MunchkinEngine Rules', () {
    test('Правило 10-го уровня: продажа и Получи уровень до 9, победа боем и Бож. вмешательством', () {
      final engine = MunchkinEngine(random: Random(1));
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          level: 8,
          classes: <MunchkinClass>[MunchkinClass.cleric],
          hand: <String>['t_lv_01', 't_lv_02', 't_g_26', 't_g_04', 'd_sp_divine'],
        ),
        guest: MunchkinPlayerState(role: PlayerRole.guest, level: 5),
        phase: MunchkinPhase.lootOrTrouble,
      );

      // 8 -> 9 через «Получи уровень» разрешено
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play_level_up',
          'cardId': 't_lv_01',
        }).ok,
        isTrue,
      );
      expect(engine.playerOf(PlayerRole.host).level, 9);

      // 9 -> 10 через «Получи уровень» ЗАПРЕЩЕНО
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play_level_up',
          'cardId': 't_lv_02',
        }).ok,
        isFalse,
      );

      // 9 -> 10 через продажу (800 + 200 = 1000 з.) ЗАПРЕЩЕНО
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'sell_gear',
          'cardIds': <String>['t_g_26', 't_g_04'],
        }).ok,
        isFalse,
      );

      // Божественное вмешательство даёт Клирику 10-й уровень и ПОБЕДУ!
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play_divine_intervention',
          'cardId': 'd_sp_divine',
        }).ok,
        isTrue,
      );
      expect(engine.playerOf(PlayerRole.host).level, 10);
      expect(engine.isGameOver, isTrue);
      expect(engine.winner, PlayerRole.host);
    });

    test('Способности 4 Классов (Воин, Волшебник, Вор, Клирик) и победа при равенстве у Воина', () {
      final engine = MunchkinEngine(random: Random(2));

      // 1. Воин: ничья (4 vs 4) -> победа, плюс Берсерк +1
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          level: 3,
          classes: <MunchkinClass>[MunchkinClass.warrior],
          hand: <String>['t_os_01', 'd_enh_4'],
        ),
        guest: MunchkinPlayerState(
          role: PlayerRole.guest,
          level: 2,
          classes: <MunchkinClass>[MunchkinClass.thief],
          hand: <String>['t_g_04'],
          equipped: <String>['t_g_06'], // Кожаная броня
        ),
        phase: MunchkinPhase.combat,
        combatMonsters: <ActiveCombatMonster>[
          ActiveCombatMonster(monsterId: 'd_m_06'), // Ур. 3
        ],
      );

      // Без берсерка 3 == 3, Воин уже выигрывает равенство!
      expect(engine.isWinningCombat, isTrue);

      // Вор соперника подрезает (-2) -> сила Воина 1 vs 3 (проигрыш)
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{
          'kind': 'thief_backstab',
          'cardId': 't_g_04',
        }).ok,
        isTrue,
      );
      expect(engine.isWinningCombat, isFalse);

      // Воин сбрасывает 2 карты в Берсерке (+2 -> сила снова 3 == 3 -> победа!)
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'warrior_berserk',
          'cardId': 't_os_01',
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'warrior_berserk',
          'cardId': 'd_enh_4',
        }).ok,
        isTrue,
      );
      expect(engine.isWinningCombat, isTrue);

      engine.applyAction(PlayerRole.guest, <String, dynamic>{'kind': 'pass_intervention'});
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'resolve_combat'}).ok,
        isTrue,
      );
      expect(engine.playerOf(PlayerRole.host).level, 4);

      // 2. Волшебник: Усмирение монстра (сброс руки >= 3 карт, сокровища без уровня)
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          level: 2,
          classes: <MunchkinClass>[MunchkinClass.wizard],
          hand: <String>['t_g_04', 't_g_06', 't_g_08'],
        ),
        guest: MunchkinPlayerState(role: PlayerRole.guest),
        phase: MunchkinPhase.combat,
        combatMonsters: <ActiveCombatMonster>[
          ActiveCombatMonster(monsterId: 'd_m_37'), // Плутониевый дракон (5 сокр.)
        ],
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'wizard_charm',
          'monsterIndex': 0,
        }).ok,
        isTrue,
      );
      expect(engine.playerOf(PlayerRole.host).level, 2); // Уровень не вырос
      expect(engine.playerOf(PlayerRole.host).hand.length, 5); // 5 сокровищ

      // 3. Клирик: Изгнание Андедов (+3 за карту)
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          level: 2,
          classes: <MunchkinClass>[MunchkinClass.cleric],
          hand: <String>['t_g_04'],
        ),
        guest: MunchkinPlayerState(role: PlayerRole.guest),
        phase: MunchkinPhase.combat,
        combatMonsters: <ActiveCombatMonster>[
          ActiveCombatMonster(monsterId: 'd_m_08'), // Нежить-скелет (Ур. 4, Андед)
        ],
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'cleric_turn_undead',
          'cardId': 't_g_04',
        }).ok,
        isTrue,
      );
      expect(engine.playerCombatStrength(PlayerRole.host), 5); // 2 + 3 = 5 > 4

      // 4. Вор: Кража шмотки (бросок 5 -> успех)
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          classes: <MunchkinClass>[MunchkinClass.thief],
          hand: <String>['t_g_04'],
        ),
        guest: MunchkinPlayerState(
          role: PlayerRole.guest,
          equipped: <String>['t_g_06'], // Кожаная броня (мелкая)
        ),
        phase: MunchkinPhase.lootOrTrouble,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'thief_steal',
          'discardCardId': 't_g_04',
          'targetCardId': 't_g_06',
          'forcedRoll': 5,
        }).ok,
        isTrue,
      );
      expect(engine.playerOf(PlayerRole.host).backpack, contains('t_g_06'));
      expect(engine.playerOf(PlayerRole.guest).equipped, isEmpty);
    });

    test('Способности 3 Рас (Эльф, Дварф, Хафлинг), Бродячая тварь, Чит!, Смерть и Приватность', () {
      final engine = MunchkinEngine(random: Random(3));

      // 1. Дварф: 6 карт лимит руки + без лимита Больших шмоток
      final dwarf = MunchkinPlayerState(
        role: PlayerRole.host,
        races: <MunchkinRace>[MunchkinRace.dwarf],
        hand: <String>['t_g_29', 't_g_33', 't_g_01', 't_g_04', 't_g_06', 't_g_08'],
      );
      final opp = MunchkinPlayerState(
        role: PlayerRole.guest,
        level: 2,
        hand: <String>['d_m_01', 't_os_01'],
      );
      engine.setupCustomState(
        host: dwarf,
        guest: opp,
        phase: MunchkinPhase.lootOrTrouble,
        hasLootedOrFought: true,
      );

      // Проверка приватности: guest не должен видеть hand host
      final guestSnap = engine.serializeForRole(PlayerRole.guest);
      final oppMap = guestSnap['opponent'] as Map<String, dynamic>;
      expect(oppMap.containsKey('hand'), isFalse);
      expect(oppMap['handCount'], 6);
      expect(guestSnap['myHand'], <String>['d_m_01', 't_os_01']);

      // Дварф надевает 1-ю Большую (Бензопила 2 руки) -> в рюкзак убирает 2-ю Большую (Огромный камень)
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'equip_card',
          'cardId': 't_g_29',
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'equip_card',
          'cardId': 't_g_33',
          'toBackpack': true,
        }).ok,
        isTrue,
      );

      // 2. Хафлинг: продажа шмотки x2 (Кольчуга Джентльмена 500 -> 1000 з. -> +1 ур.)
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          level: 1,
          races: <MunchkinRace>[MunchkinRace.halfling],
          hand: <String>['t_g_11'], // 500 з.
        ),
        guest: MunchkinPlayerState(role: PlayerRole.guest),
        phase: MunchkinPhase.lootOrTrouble,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'sell_gear',
          'cardIds': <String>['t_g_11'],
        }).ok,
        isTrue,
      );
      expect(engine.playerOf(PlayerRole.host).level, 2);

      // 3. Чит! + Бродячая тварь + Эльф (+1 к смывке) + Смерть (мародёрство)
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          level: 6,
          races: <MunchkinRace>[MunchkinRace.elf],
          hand: <String>['d_sp_cheat', 't_g_26', 'd_wm_1', 'd_m_37'],
          equipped: <String>['t_g_13'], // Башмаки 400 з.
        ),
        guest: MunchkinPlayerState(role: PlayerRole.guest, hand: <String>[]),
        phase: MunchkinPhase.combat,
        combatMonsters: <ActiveCombatMonster>[
          ActiveCombatMonster(monsterId: 'd_m_02'),
        ],
      );

      // Вне боя проверяем Чит! отдельно
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          level: 6,
          races: <MunchkinRace>[MunchkinRace.elf],
          hand: <String>['d_sp_cheat', 't_g_26'], // Посох напалма 800 з. (Только Волшебник)
          equipped: <String>['t_g_13'], // 400 з.
        ),
        guest: MunchkinPlayerState(role: PlayerRole.guest),
        phase: MunchkinPhase.lootOrTrouble,
      );
      // Без Чита Эльф не может надеть Посох напалма (только Волшебник)
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'equip_card',
          'cardId': 't_g_26',
        }).ok,
        isFalse,
      );
      // С Читом надевает без ограничений!
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play_cheat',
          'cheatCardId': 'd_sp_cheat',
          'targetCardId': 't_g_26',
        }).ok,
        isTrue,
      );
      expect(engine.playerOf(PlayerRole.host).equipped, contains('t_g_26'));

      // Бродячая тварь + Плутониевый дракон (Смерть) + Эльф смывка
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          level: 6,
          races: <MunchkinRace>[MunchkinRace.elf],
          hand: <String>['d_wm_1', 'd_m_37'],
          equipped: <String>['t_g_26', 't_g_13'], // 800 з. и 400 з.
        ),
        guest: MunchkinPlayerState(role: PlayerRole.guest),
        phase: MunchkinPhase.combat,
        combatMonsters: <ActiveCombatMonster>[
          ActiveCombatMonster(monsterId: 'd_m_02'), // Хромой гоблин (+1 к смывке)
        ],
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play_wandering_monster',
          'wanderingCardId': 'd_wm_1',
          'monsterCardId': 'd_m_37',
        }).ok,
        isTrue,
      );
      expect(engine.combatMonsters.length, 2);

      // Смывка от 2 монстров: на 1-го (Гоблин, mod +1 и Эльф +1) бросок 3 -> 5 -> УСПЕХ!
      // На 2-го (Дракон, Эльф +1) бросок 2 -> 3 -> ПРОВАЛ -> СМЕРТЬ! Соперник забирает самую дорогую шмотку (t_g_26 = 800 з.)!
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'attempt_run_away',
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'roll_run_away',
          'forcedRoll': 3,
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'roll_run_away',
          'forcedRoll': 2,
        }).ok,
        isTrue,
      );
      expect(engine.playerOf(PlayerRole.host).equipped, isEmpty);
      expect(engine.playerOf(PlayerRole.guest).hand, contains('t_g_26'));
    });

    test('От щедрот: передача карт отстающему сопернику', () {
      final engine = MunchkinEngine(random: Random(4));
      engine.setupCustomState(
        host: MunchkinPlayerState(
          role: PlayerRole.host,
          level: 5,
          hand: <String>['t_g_01', 't_g_02', 't_g_03', 't_g_04', 't_g_05', 't_g_06'],
        ),
        guest: MunchkinPlayerState(role: PlayerRole.guest, level: 2),
        phase: MunchkinPhase.lootOrTrouble,
        hasLootedOrFought: true,
      );

      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'end_turn'}).ok,
        isTrue,
      );
      expect(engine.phase, MunchkinPhase.charity);
      // Сбросить нельзя, т.к. соперник ниже уровнем
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'charity_discard',
          'cardId': 't_g_06',
        }).ok,
        isFalse,
      );
      // Отдать можно и ход переходит к сопернику!
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'charity_give',
          'cardId': 't_g_06',
        }).ok,
        isTrue,
      );
      expect(engine.playerOf(PlayerRole.guest).hand, contains('t_g_06'));
      expect(engine.activePlayer, PlayerRole.guest);
    });
  });
}
