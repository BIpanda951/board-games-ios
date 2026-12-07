import 'dart:math';

import 'package:board_games/core/models/player_role.dart';
import 'package:board_games/games/uno101/one_hundred_one_engine.dart';
import 'package:board_games/games/uno101/uno101_models.dart';
import 'package:board_games/games/uno101/uno_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UnoEngine (108 карт)', () {
    test('Официальная колода ровно 108 карт, Reverse работает как Skip вдвоём и штраф UNO', () {
      expect(UnoEngine.buildStandard108Deck().length, 108);

      final engine = UnoEngine(random: Random(1));
      engine.setupCustomState(
        hostHand: const <UnoCard>[
          UnoCard(id: 'h1', color: UnoColor.red, value: UnoValue.reverse),
          UnoCard(id: 'h2', color: UnoColor.red, value: UnoValue.five),
          UnoCard(id: 'h3', color: UnoColor.blue, value: UnoValue.seven),
        ],
        guestHand: const <UnoCard>[
          UnoCard(id: 'g1', color: UnoColor.green, value: UnoValue.two),
          UnoCard(id: 'g2', color: UnoColor.yellow, value: UnoValue.nine),
        ],
        topDiscard: const UnoCard(
          id: 't0',
          color: UnoColor.red,
          value: UnoValue.one,
        ),
        activeColor: UnoColor.red,
        drawPile: UnoEngine.buildStandard108Deck().take(10).toList(),
        turn: PlayerRole.host,
      );

      // Reverse вдвоём оставляет ход у host
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play',
          'cardId': 'h1',
        }).ok,
        isTrue,
      );
      expect(engine.turn, PlayerRole.host);

      // Играем h2 (остаётся 1 карта, UNO не нажато!) -> guest ловит штраф +2
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play',
          'cardId': 'h2',
        }).ok,
        isTrue,
      );
      expect(engine.handOf(PlayerRole.host).length, 1);
      expect(engine.unoVulnerable, PlayerRole.host);

      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{
          'kind': 'catch_uno',
        }).ok,
        isTrue,
      );
      expect(engine.handOf(PlayerRole.host).length, 3);
    });
  });

  group('OneHundredOneEngine (101, 36 карт)', () {
    test('Спецкарты 6 (покрытие), 7 (накопление), Туз, Дама, Король Пик и сгорание 101 -> 0', () {
      final engine = OneHundredOneEngine(random: Random(2));
      engine.setupCustomState(
        hostHand: const <Card101>[
          Card101(6, 'hearts'),
          Card101(7, 'hearts'),
          Card101(14, 'clubs'),
          Card101(13, 'spades'),
        ],
        guestHand: const <Card101>[
          Card101(7, 'diamonds'),
          Card101(12, 'clubs'),
          Card101(8, 'spades'),
        ],
        topDiscard: const Card101(9, 'hearts'),
        activeSuit: 'hearts',
        drawPile: OneHundredOneEngine.build36Deck().take(15).toList(),
        turn: PlayerRole.host,
      );

      // 1) Играем 6♥ -> ход остаётся у host, пока не покроет 6-ку!
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play',
          'rank': 6,
          'suit': 'hearts',
        }).ok,
        isTrue,
      );
      expect(engine.mustCoverSix, isTrue);
      expect(engine.turn, PlayerRole.host);

      // Покрываем 7♥ -> +2 на guest, ход переходит к guest
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play',
          'rank': 7,
          'suit': 'hearts',
        }).ok,
        isTrue,
      );
      expect(engine.mustCoverSix, isFalse);
      expect(engine.pendingDrawCount, 2);
      expect(engine.turn, PlayerRole.guest);

      // Guest перебивает 7♦ -> накопление +4!
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{
          'kind': 'play',
          'rank': 7,
          'suit': 'diamonds',
        }).ok,
        isTrue,
      );
      expect(engine.pendingDrawCount, 4);
      expect(engine.turn, PlayerRole.host);

      // Host не имеет 7 -> берёт +4 карты
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'draw',
        }).ok,
        isTrue,
      );
      expect(engine.handOf(PlayerRole.host).length, 6);
      expect(engine.pendingDrawCount, 0);
      expect(engine.turn, PlayerRole.guest);

      // Проверка точного сгорания 101 -> 0:
      // Guest имеет 91 очко, в конце раунда у него остаётся 10♣ (10 очков) => ровно 101 => сгорает до 0!
      engine.setupCustomState(
        hostHand: const <Card101>[Card101(8, 'hearts')],
        guestHand: const <Card101>[Card101(10, 'clubs')],
        topDiscard: const Card101(9, 'hearts'),
        activeSuit: 'hearts',
        drawPile: OneHundredOneEngine.build36Deck().take(5).toList(),
        turn: PlayerRole.host,
        hostScore: 0,
        guestScore: 91,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'play',
          'rank': 8,
          'suit': 'hearts',
        }).ok,
        isTrue,
      );
      expect(engine.roundOver, isTrue);
      expect(engine.scoreOf(PlayerRole.guest), 0);
      expect(engine.isGameOver, isFalse);
    });
  });
}
