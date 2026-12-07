enum Uno101Variant {
  uno('uno', 'UNO (108 карт)'),
  oneHundredOne('101', '101 (36 карт)');

  const Uno101Variant(this.wireName, this.russianTitle);

  final String wireName;
  final String russianTitle;

  static Uno101Variant fromWire(String? value) {
    return value == '101' ? Uno101Variant.oneHundredOne : Uno101Variant.uno;
  }
}

enum UnoColor {
  red('red', 'Красный'),
  blue('blue', 'Синий'),
  green('green', 'Зелёный'),
  yellow('yellow', 'Жёлтый'),
  wild('wild', 'Дикий');

  const UnoColor(this.wireName, this.russianTitle);

  final String wireName;
  final String russianTitle;

  static UnoColor fromWire(String? value) {
    return UnoColor.values.firstWhere(
      (c) => c.wireName == value,
      orElse: () => UnoColor.red,
    );
  }
}

enum UnoValue {
  zero('0', '0'),
  one('1', '1'),
  two('2', '2'),
  three('3', '3'),
  four('4', '4'),
  five('5', '5'),
  six('6', '6'),
  seven('7', '7'),
  eight('8', '8'),
  nine('9', '9'),
  skip('skip', '⊘'),
  reverse('reverse', '⇄'),
  drawTwo('draw2', '+2'),
  wild('wild', 'W'),
  wildDrawFour('wild4', '+4');

  const UnoValue(this.wireName, this.symbol);

  final String wireName;
  final String symbol;

  bool get isWild => this == UnoValue.wild || this == UnoValue.wildDrawFour;
}

class UnoCard {
  const UnoCard({
    required this.id,
    required this.color,
    required this.value,
  });

  final String id;
  final UnoColor color;
  final UnoValue value;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'color': color.wireName,
        'value': value.wireName,
        'symbol': value.symbol,
      };
}

class Card101 {
  const Card101(this.rank, this.suit);

  /// 6..14 (11=J, 12=Q, 13=K, 14=A).
  final int rank;
  final String suit;

  String get id => '${rank}_$suit';

  int get penaltyPoints {
    switch (rank) {
      case 14:
        return 11;
      case 13:
        return 4;
      case 12:
        return suit == 'spades' ? 20 : 3;
      case 11:
        return 2;
      case 10:
        return 10;
      default:
        return 0;
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'rank': rank,
        'suit': suit,
      };

  @override
  bool operator ==(Object other) =>
      other is Card101 && other.rank == rank && other.suit == suit;

  @override
  int get hashCode => Object.hash(rank, suit);
}
