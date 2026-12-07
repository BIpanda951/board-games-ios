enum CheckerColor {
  white('white', 'Белые'),
  black('black', 'Чёрные');

  const CheckerColor(this.wireName, this.russianTitle);

  final String wireName;
  final String russianTitle;

  CheckerColor get opposite =>
      this == CheckerColor.white ? CheckerColor.black : CheckerColor.white;

  static CheckerColor fromWire(String? value) {
    return value == 'black' ? CheckerColor.black : CheckerColor.white;
  }
}

class CheckerPiece {
  const CheckerPiece(this.color, {this.isKing = false});

  final CheckerColor color;
  final bool isKing;

  CheckerPiece copyWith({bool? isKing}) {
    return CheckerPiece(color, isKing: isKing ?? this.isKing);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'color': color.wireName,
        'isKing': isKing,
      };

  factory CheckerPiece.fromJson(Map<String, dynamic> json) {
    return CheckerPiece(
      CheckerColor.fromWire(json['color'] as String?),
      isKing: json['isKing'] == true,
    );
  }
}

class CheckerPos {
  const CheckerPos(this.row, this.col);

  final int row;
  final int col;

  bool get isValid => row >= 0 && row < 8 && col >= 0 && col < 8;
  bool get isDark => (row + col) % 2 == 1;
  String get key => '$row,$col';

  @override
  bool operator ==(Object other) =>
      other is CheckerPos && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);
}

enum CheckersStatus {
  playing('playing'),
  whiteWins('white_wins'),
  blackWins('black_wins'),
  whiteWinsResign('white_resign'),
  blackWinsResign('black_resign'),
  drawAgreement('draw_agreement');

  const CheckersStatus(this.wireName);

  final String wireName;

  bool get isGameOver => this != CheckersStatus.playing;

  static CheckersStatus fromWire(String? value) {
    return CheckersStatus.values.firstWhere(
      (s) => s.wireName == value,
      orElse: () => CheckersStatus.playing,
    );
  }
}
