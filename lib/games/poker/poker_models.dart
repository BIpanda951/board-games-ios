enum CardSuit {
  spades('spades', 'Пики'),
  clubs('clubs', 'Трефы'),
  hearts('hearts', 'Черви'),
  diamonds('diamonds', 'Бубны');

  const CardSuit(this.wireName, this.russianTitle);

  final String wireName;
  final String russianTitle;

  bool get isRed => this == CardSuit.hearts || this == CardSuit.diamonds;

  static CardSuit fromWire(String? value) {
    return CardSuit.values.firstWhere(
      (s) => s.wireName == value,
      orElse: () => CardSuit.spades,
    );
  }
}

class PlayingCard {
  const PlayingCard(this.rank, this.suit);

  /// Достоинство карты: 2..10, 11=J, 12=Q, 13=K, 14=A.
  final int rank;
  final CardSuit suit;

  String get rankLabel {
    switch (rank) {
      case 14:
        return 'A';
      case 13:
        return 'K';
      case 12:
        return 'Q';
      case 11:
        return 'J';
      default:
        return '$rank';
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'rank': rank,
        'suit': suit.wireName,
      };

  factory PlayingCard.fromJson(Map<String, dynamic> json) {
    return PlayingCard(
      json['rank'] as int,
      CardSuit.fromWire(json['suit'] as String?),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlayingCard && other.rank == rank && other.suit == suit;

  @override
  int get hashCode => Object.hash(rank, suit);

  @override
  String toString() => '$rankLabel(${suit.wireName})';
}

enum HandCategory {
  highCard(0, 'Старшая карта'),
  onePair(1, 'Пара'),
  twoPair(2, 'Две пары'),
  threeOfAKind(3, 'Сет'),
  straight(4, 'Стрит'),
  flush(5, 'Флеш'),
  fullHouse(6, 'Фулл-хаус'),
  fourOfAKind(7, 'Каре'),
  straightFlush(8, 'Стрит-флеш'),
  royalFlush(9, 'Роял-флеш');

  const HandCategory(this.strength, this.russianTitle);

  final int strength;
  final String russianTitle;
}

class EvaluatedHand implements Comparable<EvaluatedHand> {
  const EvaluatedHand({
    required this.category,
    required this.tiebreakers,
    required this.bestFive,
  });

  final HandCategory category;
  final List<int> tiebreakers;
  final List<PlayingCard> bestFive;

  @override
  int compareTo(EvaluatedHand other) {
    if (category.strength != other.category.strength) {
      return category.strength.compareTo(other.category.strength);
    }
    final len = tiebreakers.length < other.tiebreakers.length
        ? tiebreakers.length
        : other.tiebreakers.length;
    for (var i = 0; i < len; i++) {
      if (tiebreakers[i] != other.tiebreakers[i]) {
        return tiebreakers[i].compareTo(other.tiebreakers[i]);
      }
    }
    return 0;
  }
}

enum PokerStreet {
  preflop('preflop', 'Префлоп'),
  flop('flop', 'Флоп'),
  turn('turn', 'Тёрн'),
  river('river', 'Ривер'),
  showdown('showdown', 'Шоудаун');

  const PokerStreet(this.wireName, this.russianTitle);

  final String wireName;
  final String russianTitle;

  static PokerStreet fromWire(String? value) {
    return PokerStreet.values.firstWhere(
      (s) => s.wireName == value,
      orElse: () => PokerStreet.preflop,
    );
  }
}
