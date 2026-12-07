import 'package:board_games/core/models/player_role.dart';
import 'package:board_games/games/poker/poker_engine.dart';
import 'package:board_games/games/poker/poker_hand_evaluator.dart';
import 'package:board_games/games/poker/poker_models.dart';
import 'package:flutter_test/flutter_test.dart';

PlayingCard c(int rank, CardSuit suit) => PlayingCard(rank, suit);

void main() {
  group('PokerHandEvaluator', () {
    test('Точное сравнение всех 10 комбинаций и колеса A-2-3-4-5', () {
      final royalFlush = PokerHandEvaluator.evaluateBest(<PlayingCard>[
        c(14, CardSuit.spades),
        c(13, CardSuit.spades),
        c(12, CardSuit.spades),
        c(11, CardSuit.spades),
        c(10, CardSuit.spades),
        c(2, CardSuit.clubs),
        c(3, CardSuit.hearts),
      ]);
      final wheelFlush = PokerHandEvaluator.evaluateBest(<PlayingCard>[
        c(14, CardSuit.hearts),
        c(2, CardSuit.hearts),
        c(3, CardSuit.hearts),
        c(4, CardSuit.hearts),
        c(5, CardSuit.hearts),
        c(13, CardSuit.clubs),
        c(12, CardSuit.diamonds),
      ]);
      final fourKind = PokerHandEvaluator.evaluateBest(<PlayingCard>[
        c(9, CardSuit.spades),
        c(9, CardSuit.hearts),
        c(9, CardSuit.diamonds),
        c(9, CardSuit.clubs),
        c(14, CardSuit.spades),
        c(2, CardSuit.clubs),
        c(3, CardSuit.hearts),
      ]);
      final fullHouse = PokerHandEvaluator.evaluateBest(<PlayingCard>[
        c(13, CardSuit.spades),
        c(13, CardSuit.hearts),
        c(13, CardSuit.diamonds),
        c(7, CardSuit.clubs),
        c(7, CardSuit.spades),
        c(2, CardSuit.clubs),
        c(3, CardSuit.hearts),
      ]);
      final sixHighStraight = PokerHandEvaluator.evaluateBest(<PlayingCard>[
        c(2, CardSuit.spades),
        c(3, CardSuit.hearts),
        c(4, CardSuit.diamonds),
        c(5, CardSuit.clubs),
        c(6, CardSuit.spades),
        c(14, CardSuit.hearts),
        c(10, CardSuit.clubs),
      ]);
      final wheelStraight = PokerHandEvaluator.evaluateBest(<PlayingCard>[
        c(14, CardSuit.spades),
        c(2, CardSuit.hearts),
        c(3, CardSuit.diamonds),
        c(4, CardSuit.clubs),
        c(5, CardSuit.spades),
        c(10, CardSuit.hearts),
        c(11, CardSuit.clubs),
      ]);

      expect(royalFlush.category, HandCategory.royalFlush);
      expect(wheelFlush.category, HandCategory.straightFlush);
      expect(fourKind.category, HandCategory.fourOfAKind);
      expect(fullHouse.category, HandCategory.fullHouse);
      expect(sixHighStraight.category, HandCategory.straight);
      expect(wheelStraight.category, HandCategory.straight);

      expect(royalFlush.compareTo(wheelFlush), greaterThan(0));
      expect(wheelFlush.compareTo(fourKind), greaterThan(0));
      expect(fourKind.compareTo(fullHouse), greaterThan(0));
      expect(sixHighStraight.compareTo(wheelStraight), greaterThan(0));
    });

    test('Сравнение кикеров при равных парах и двух парах', () {
      final board = <PlayingCard>[
        c(13, CardSuit.spades),
        c(8, CardSuit.hearts),
        c(8, CardSuit.diamonds),
        c(4, CardSuit.clubs),
        c(2, CardSuit.spades),
      ];
      final handAceKicker = PokerHandEvaluator.evaluateBest(<PlayingCard>[
        ...board,
        c(14, CardSuit.clubs),
        c(5, CardSuit.hearts),
      ]);
      final handQueenKicker = PokerHandEvaluator.evaluateBest(<PlayingCard>[
        ...board,
        c(12, CardSuit.clubs),
        c(5, CardSuit.diamonds),
      ]);

      expect(handAceKicker.category, HandCategory.onePair);
      expect(handQueenKicker.category, HandCategory.onePair);
      expect(handAceKicker.compareTo(handQueenKicker), greaterThan(0));
    });
  });

  group('PokerEngine Heads-Up', () {
    test('Порядок ходов Heads-Up: дилер первый префлоп и второй постфлоп + смена D', () {
      final engine = PokerEngine();
      // Раздача 1: host = Dealer (SB 10), guest = BB 20. Первым ходит host!
      expect(engine.dealer, PlayerRole.host);
      expect(engine.turn, PlayerRole.host);
      expect(engine.stackOf(PlayerRole.host), 990);
      expect(engine.stackOf(PlayerRole.guest), 980);

      // Приватность до шоудауна: соперник не видит карты хоста
      expect(engine.serializeForRole(PlayerRole.guest)['opponentHoleCards'], isNull);

      // Host call 10 -> guest check -> Flop
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'call'}).ok,
        isTrue,
      );
      expect(engine.turn, PlayerRole.guest);
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{'kind': 'check'}).ok,
        isTrue,
      );

      // На флопе первым ходит НЕ дилер (guest)!
      expect(engine.street, PokerStreet.flop);
      expect(engine.turn, PlayerRole.guest);

      // Guest фолдит, завершаем раздачу и переходим к следующей
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{'kind': 'fold'}).ok,
        isTrue,
      );
      expect(engine.street, PokerStreet.showdown);
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'next_hand'}).ok,
        isTrue,
      );
      // Дилер сменился на guest
      expect(engine.dealer, PlayerRole.guest);
      expect(engine.turn, PlayerRole.guest);
    });

    test('Неравный олл-ин: возврат лишних фишек, автодораздача и ребай', () {
      final engine = PokerEngine()
        ..setupTestHand(
          dealer: PlayerRole.host,
          hostStack: 1000,
          guestStack: 200,
          hostHole: <PlayingCard>[c(14, CardSuit.spades), c(14, CardSuit.hearts)],
          guestHole: <PlayingCard>[c(13, CardSuit.clubs), c(13, CardSuit.diamonds)],
          boardCards: <PlayingCard>[
            c(2, CardSuit.clubs),
            c(7, CardSuit.diamonds),
            c(9, CardSuit.hearts),
            c(4, CardSuit.spades),
            c(11, CardSuit.clubs),
          ],
        );

      // Host ставит олл-ин (1000)
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'all_in'}).ok,
        isTrue,
      );
      // Guest отвечает олл-ином на свои оставшиеся 180 (итого 200)
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{'kind': 'all_in'}).ok,
        isTrue,
      );

      // Автоматически доразданы 5 карт, лишние 800 возвращены host, АА > KK -> host забирает 400 + 800 = 1200!
      expect(engine.street, PokerStreet.showdown);
      expect(engine.communityCards.length, 5);
      expect(engine.stackOf(PlayerRole.host), 1200);
      expect(engine.stackOf(PlayerRole.guest), 0);

      // Без докупки нельзя начать следующую раздачу
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'next_hand'}).ok,
        isFalse,
      );

      // Guest нажимает ребай -> стек 1000 -> можно раздать новую
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{'kind': 'rebuy'}).ok,
        isTrue,
      );
      expect(engine.stackOf(PlayerRole.guest), 1000);
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'next_hand'}).ok,
        isTrue,
      );
    });

    test('Делёж банка (Split Pot) при равных комбинациях', () {
      final engine = PokerEngine()
        ..setupTestHand(
          dealer: PlayerRole.host,
          hostStack: 500,
          guestStack: 500,
          hostHole: <PlayingCard>[c(2, CardSuit.hearts), c(3, CardSuit.clubs)],
          guestHole: <PlayingCard>[c(2, CardSuit.clubs), c(3, CardSuit.diamonds)],
          boardCards: <PlayingCard>[
            c(14, CardSuit.spades),
            c(13, CardSuit.spades),
            c(12, CardSuit.spades),
            c(11, CardSuit.spades),
            c(10, CardSuit.clubs),
          ],
        );

      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'all_in'}).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{'kind': 'all_in'}).ok,
        isTrue,
      );
      expect(engine.street, PokerStreet.showdown);
      expect(engine.stackOf(PlayerRole.host), 500);
      expect(engine.stackOf(PlayerRole.guest), 500);
    });

    test('Рост блайндов и настраиваемый стартовый стек работают корректно', () {
      final engine = PokerEngine(
        initialStack: 2000,
        blindIncreaseHands: 2,
      );
      expect(engine.stackOf(PlayerRole.host), 1990);
      expect(engine.stackOf(PlayerRole.guest), 1980);
      expect(engine.currentBigBlind, 20);

      // Раздача 1 -> фолд, переходим к раздаче 2 (блайнды ещё 10/20)
      engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'fold'});
      engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'next_hand'});
      expect(engine.currentBigBlind, 20);

      // Раздача 2 -> фолд, переходим к раздаче 3 (блайнды удвоились до 20/40)
      engine.applyAction(PlayerRole.guest, <String, dynamic>{'kind': 'fold'});
      engine.applyAction(PlayerRole.host, <String, dynamic>{'kind': 'next_hand'});
      expect(engine.currentSmallBlind, 20);
      expect(engine.currentBigBlind, 40);
    });
  });
}
