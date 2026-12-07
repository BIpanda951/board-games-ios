enum DurakMode {
  throwIn('throw_in', 'Подкидной'),
  transfer('transfer', 'Переводной');

  const DurakMode(this.wireName, this.russianTitle);

  final String wireName;
  final String russianTitle;

  static DurakMode fromWire(String? value) {
    return value == 'transfer' ? DurakMode.transfer : DurakMode.throwIn;
  }
}

class DurakCard {
  const DurakCard(this.rank, this.suit);

  /// Достоинство: 6..14 (11=J, 12=Q, 13=K, 14=A).
  final int rank;

  /// Масть: spades, clubs, hearts, diamonds.
  final String suit;

  String get id => '${rank}_$suit';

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

  String get suitRussian {
    switch (suit) {
      case 'spades':
        return 'Пики';
      case 'clubs':
        return 'Трефы';
      case 'hearts':
        return 'Черви';
      case 'diamonds':
        return 'Бубны';
      default:
        return suit;
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'rank': rank,
        'suit': suit,
      };

  factory DurakCard.fromJson(Map<String, dynamic> json) {
    return DurakCard(json['rank'] as int, json['suit'] as String);
  }

  @override
  bool operator ==(Object other) =>
      other is DurakCard && other.rank == rank && other.suit == suit;

  @override
  int get hashCode => Object.hash(rank, suit);
}

class DurakPair {
  const DurakPair({required this.attack, this.defense});

  final DurakCard attack;
  final DurakCard? defense;

  bool get isDefended => defense != null;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'attack': attack.toJson(),
        'defense': defense?.toJson(),
      };

  factory DurakPair.fromJson(Map<String, dynamic> json) {
    return DurakPair(
      attack: DurakCard.fromJson(json['attack'] as Map<String, dynamic>),
      defense: json['defense'] != null
          ? DurakCard.fromJson(json['defense'] as Map<String, dynamic>)
          : null,
    );
  }
}

enum DurakStatus {
  playing('playing'),
  hostWins('host_wins'),
  guestWins('guest_wins'),
  draw('draw'),
  hostWinsResign('host_resign'),
  guestWinsResign('guest_resign');

  const DurakStatus(this.wireName);

  final String wireName;

  bool get isGameOver => this != DurakStatus.playing;
}
