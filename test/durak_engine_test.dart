import 'dart:math';

import 'package:board_games/core/models/player_role.dart';
import 'package:board_games/games/durak/durak_engine.dart';
import 'package:board_games/games/durak/durak_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DurakEngine', () {
    test('Лимит 5 карт до первого Бито, 6 после Бито и порядок добора', () {
      final engine = DurakEngine(random: Random(1));
      // 7 семёрок/восьмёрок на руках, чтобы проверить лимит 5 -> 6
      engine.setupCustomState(
        hostHand: const <DurakCard>[
          DurakCard(6, 'clubs'),
          DurakCard(6, 'diamonds'),
          DurakCard(6, 'hearts'),
          DurakCard(8, 'diamonds'),
          DurakCard(8, 'hearts'),
          DurakCard(6, 'spades'),
          DurakCard(7, 'clubs'),
          DurakCard(7, 'diamonds'),
          DurakCard(7, 'hearts'),
          DurakCard(7, 'spades'),
        ],
        guestHand: const <DurakCard>[
          DurakCard(8, 'clubs'),
          DurakCard(9, 'clubs'),
          DurakCard(9, 'diamonds'),
          DurakCard(9, 'hearts'),
          DurakCard(10, 'clubs'),
          DurakCard(10, 'diamonds'),
          DurakCard(10, 'hearts'),
        ],
        // Колода (снизу вверх): 2 карты, чтобы проверить, кто добирает первым
        deckBottomToTop: const <DurakCard>[
          DurakCard(14, 'spades'), // достанется второму
          DurakCard(13, 'spades'), // достанется первому (атакующему)
        ],
        trumpSuit: 'spades',
        attacker: PlayerRole.host,
        hadFirstBito: false,
      );

      expect(engine.boutMaxPairs, 5);

      // Заставим гостя нажать «Беру» после 6♣, а затем подкидываем 6♦, 6♥ + не можем >5 карт
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'attack',
          'rank': 6,
          'suit': 'clubs',
        }).ok,
        isTrue,
      );
      // Отбиваемся 8♣
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{
          'kind': 'defend',
          'rank': 8,
          'suit': 'clubs',
          'pairIndex': 0,
        }).ok,
        isTrue,
      );
      // Подкидываем 8♦, 8♥, 6♦, 6♥ (итого 5 карт)
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'attack',
          'rank': 8,
          'suit': 'diamonds',
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'attack',
          'rank': 8,
          'suit': 'hearts',
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'attack',
          'rank': 6,
          'suit': 'diamonds',
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'attack',
          'rank': 6,
          'suit': 'hearts',
        }).ok,
        isTrue,
      );
      expect(engine.table.length, 5);
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'attack',
          'rank': 6,
          'suit': 'spades',
        }).ok,
        isFalse,
      );

      // Отбиваем оставшиеся 4 карты
      engine.applyAction(PlayerRole.guest, <String, dynamic>{
        'kind': 'defend',
        'rank': 9,
        'suit': 'diamonds',
        'pairIndex': 1,
      });
      engine.applyAction(PlayerRole.guest, <String, dynamic>{
        'kind': 'defend',
        'rank': 9,
        'suit': 'hearts',
        'pairIndex': 2,
      });
      engine.applyAction(PlayerRole.guest, <String, dynamic>{
        'kind': 'defend',
        'rank': 10,
        'suit': 'hearts',
        'pairIndex': 4,
      });
      // На пару 3 (6♦) положим 10♦
      engine.applyAction(PlayerRole.guest, <String, dynamic>{
        'kind': 'defend',
        'rank': 10,
        'suit': 'diamonds',
        'pairIndex': 3,
      });

      // Бито! Первым добирает host (атаковавший) -> получает K♠ (13), затем guest -> A♠ (14)
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'bito',
        }).ok,
        isTrue,
      );
      expect(engine.hadFirstBito, isTrue);
      expect(engine.boutMaxPairs, 6);
      expect(engine.handOf(PlayerRole.host), contains(const DurakCard(13, 'spades')));
      expect(engine.handOf(PlayerRole.guest), contains(const DurakCard(14, 'spades')));
      expect(engine.attacker, PlayerRole.guest);
    });

    test('Переводной дурак: перевод меняет роли и запрещён при малом числе карт', () {
      final engine = DurakEngine(mode: DurakMode.transfer, random: Random(2));
      engine.setupCustomState(
        hostHand: const <DurakCard>[
          DurakCard(7, 'clubs'),
          DurakCard(10, 'hearts'),
        ],
        guestHand: const <DurakCard>[
          DurakCard(7, 'diamonds'),
          DurakCard(9, 'spades'),
        ],
        deckBottomToTop: const <DurakCard>[DurakCard(6, 'spades')],
        trumpSuit: 'spades',
        attacker: PlayerRole.host,
      );

      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'attack',
          'rank': 7,
          'suit': 'clubs',
        }).ok,
        isTrue,
      );
      // После атаки у host осталась 1 карта — перевести можно? Нет! 1+1 = 2 > 1 оставшейся карты у host!
      final blockedTransfer = engine.applyAction(
        PlayerRole.guest,
        <String, dynamic>{
          'kind': 'transfer',
          'rank': 7,
          'suit': 'diamonds',
        },
      );
      expect(blockedTransfer.ok, isFalse);

      // Если у host 2 карты в руке (изначально 3), перевод разрешён!
      engine.setupCustomState(
        hostHand: const <DurakCard>[
          DurakCard(7, 'clubs'),
          DurakCard(10, 'hearts'),
          DurakCard(11, 'hearts'),
        ],
        guestHand: const <DurakCard>[
          DurakCard(7, 'diamonds'),
          DurakCard(9, 'spades'),
        ],
        deckBottomToTop: const <DurakCard>[DurakCard(6, 'spades')],
        trumpSuit: 'spades',
        attacker: PlayerRole.host,
      );
      engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'attack',
        'rank': 7,
        'suit': 'clubs',
      });
      final okTransfer = engine.applyAction(
        PlayerRole.guest,
        <String, dynamic>{
          'kind': 'transfer',
          'rank': 7,
          'suit': 'diamonds',
        },
      );
      expect(okTransfer.ok, isTrue);
      expect(engine.table.length, 2);
      expect(engine.attacker, PlayerRole.guest);
      expect(engine.defender, PlayerRole.host);
    });
  });
}
