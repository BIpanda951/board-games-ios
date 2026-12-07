import 'poker_models.dart';

/// Точный оценщик покерных комбинаций (5..7 карт) с кикерами и дележом банка.
abstract final class PokerHandEvaluator {
  static EvaluatedHand evaluateBest(List<PlayingCard> cards) {
    assert(cards.length >= 5);
    if (cards.length == 5) {
      return _evaluateFive(cards);
    }

    EvaluatedHand? best;
    final n = cards.length;
    for (var a = 0; a < n - 4; a++) {
      for (var b = a + 1; b < n - 3; b++) {
        for (var c = b + 1; c < n - 2; c++) {
          for (var d = c + 1; d < n - 1; d++) {
            for (var e = d + 1; e < n; e++) {
              final hand = _evaluateFive(<PlayingCard>[
                cards[a],
                cards[b],
                cards[c],
                cards[d],
                cards[e],
              ]);
              if (best == null || hand.compareTo(best) > 0) {
                best = hand;
              }
            }
          }
        }
      }
    }
    return best!;
  }

  static EvaluatedHand _evaluateFive(List<PlayingCard> cards) {
    final sorted = List<PlayingCard>.from(cards)
      ..sort((a, b) => b.rank.compareTo(a.rank));

    final isFlush = sorted.every((c) => c.suit == sorted.first.suit);

    final rankCounts = <int, int>{};
    for (final c in sorted) {
      rankCounts[c.rank] = (rankCounts[c.rank] ?? 0) + 1;
    }

    // Группы по (количество, ранг) по убыванию
    final groups = rankCounts.entries.toList()
      ..sort((a, b) {
        if (a.value != b.value) {
          return b.value.compareTo(a.value);
        }
        return b.key.compareTo(a.key);
      });

    final ranksDesc = sorted.map((c) => c.rank).toList(growable: false);
    final straightHigh = _detectStraightHigh(ranksDesc);
    final isStraight = straightHigh != null;

    if (isFlush && isStraight) {
      if (straightHigh == 14) {
        return EvaluatedHand(
          category: HandCategory.royalFlush,
          tiebreakers: const <int>[14],
          bestFive: sorted,
        );
      }
      return EvaluatedHand(
        category: HandCategory.straightFlush,
        tiebreakers: <int>[straightHigh],
        bestFive: sorted,
      );
    }

    if (groups[0].value == 4) {
      return EvaluatedHand(
        category: HandCategory.fourOfAKind,
        tiebreakers: <int>[groups[0].key, groups[1].key],
        bestFive: sorted,
      );
    }

    if (groups[0].value == 3 && groups[1].value == 2) {
      return EvaluatedHand(
        category: HandCategory.fullHouse,
        tiebreakers: <int>[groups[0].key, groups[1].key],
        bestFive: sorted,
      );
    }

    if (isFlush) {
      return EvaluatedHand(
        category: HandCategory.flush,
        tiebreakers: ranksDesc,
        bestFive: sorted,
      );
    }

    if (isStraight) {
      return EvaluatedHand(
        category: HandCategory.straight,
        tiebreakers: <int>[straightHigh],
        bestFive: sorted,
      );
    }

    if (groups[0].value == 3) {
      final kickers = groups.skip(1).map((g) => g.key).toList(growable: false);
      return EvaluatedHand(
        category: HandCategory.threeOfAKind,
        tiebreakers: <int>[groups[0].key, ...kickers],
        bestFive: sorted,
      );
    }

    if (groups[0].value == 2 && groups[1].value == 2) {
      final highPair = groups[0].key;
      final lowPair = groups[1].key;
      final kicker = groups[2].key;
      return EvaluatedHand(
        category: HandCategory.twoPair,
        tiebreakers: <int>[highPair, lowPair, kicker],
        bestFive: sorted,
      );
    }

    if (groups[0].value == 2) {
      final kickers = groups.skip(1).map((g) => g.key).toList(growable: false);
      return EvaluatedHand(
        category: HandCategory.onePair,
        tiebreakers: <int>[groups[0].key, ...kickers],
        bestFive: sorted,
      );
    }

    return EvaluatedHand(
      category: HandCategory.highCard,
      tiebreakers: ranksDesc,
      bestFive: sorted,
    );
  }

  static int? _detectStraightHigh(List<int> ranksDesc) {
    final unique = ranksDesc.toSet().toList()..sort((a, b) => b.compareTo(a));
    if (unique.length != 5) {
      return null;
    }
    if (unique[0] - unique[4] == 4) {
      return unique[0];
    }
    // Колесо A-2-3-4-5
    if (unique[0] == 14 &&
        unique[1] == 5 &&
        unique[2] == 4 &&
        unique[3] == 3 &&
        unique[4] == 2) {
      return 5;
    }
    return null;
  }
}
