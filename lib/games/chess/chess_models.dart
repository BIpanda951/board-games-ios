enum ChessColor {
  white('white', 'Белые'),
  black('black', 'Чёрные');

  const ChessColor(this.wireName, this.russianTitle);

  final String wireName;
  final String russianTitle;

  ChessColor get opposite =>
      this == ChessColor.white ? ChessColor.black : ChessColor.white;

  static ChessColor fromWire(String? value) {
    return value == 'black' ? ChessColor.black : ChessColor.white;
  }
}

enum ChessPieceType {
  king('king', 'Король'),
  queen('queen', 'Ферзь'),
  rook('rook', 'Ладья'),
  bishop('bishop', 'Слон'),
  knight('knight', 'Конь'),
  pawn('pawn', 'Пешка');

  const ChessPieceType(this.wireName, this.russianTitle);

  final String wireName;
  final String russianTitle;

  static ChessPieceType fromWire(String? value) {
    return ChessPieceType.values.firstWhere(
      (t) => t.wireName == value,
      orElse: () => ChessPieceType.queen,
    );
  }
}

class ChessPiece {
  const ChessPiece(this.color, this.type);

  final ChessColor color;
  final ChessPieceType type;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'color': color.wireName,
        'type': type.wireName,
      };

  factory ChessPiece.fromJson(Map<String, dynamic> json) {
    return ChessPiece(
      ChessColor.fromWire(json['color'] as String?),
      ChessPieceType.fromWire(json['type'] as String?),
    );
  }
}

class BoardPos {
  const BoardPos(this.row, this.col);

  final int row;
  final int col;

  bool get isValid => row >= 0 && row < 8 && col >= 0 && col < 8;

  String get key => '$row,$col';

  @override
  bool operator ==(Object other) =>
      other is BoardPos && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);
}

class ChessMove {
  const ChessMove({
    required this.from,
    required this.to,
    this.promotion,
    this.isCastling = false,
    this.isEnPassant = false,
  });

  final BoardPos from;
  final BoardPos to;
  final ChessPieceType? promotion;
  final bool isCastling;
  final bool isEnPassant;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fromRow': from.row,
        'fromCol': from.col,
        'toRow': to.row,
        'toCol': to.col,
        if (promotion != null) 'promotion': promotion!.wireName,
        'isCastling': isCastling,
        'isEnPassant': isEnPassant,
      };

  factory ChessMove.fromJson(Map<String, dynamic> json) {
    return ChessMove(
      from: BoardPos(json['fromRow'] as int, json['fromCol'] as int),
      to: BoardPos(json['toRow'] as int, json['toCol'] as int),
      promotion: json['promotion'] != null
          ? ChessPieceType.fromWire(json['promotion'] as String?)
          : null,
      isCastling: json['isCastling'] == true,
      isEnPassant: json['isEnPassant'] == true,
    );
  }
}

enum ChessStatus {
  playing('playing'),
  whiteWinsCheckmate('white_checkmate'),
  blackWinsCheckmate('black_checkmate'),
  whiteWinsResign('white_resign'),
  blackWinsResign('black_resign'),
  drawStalemate('draw_stalemate'),
  drawInsufficientMaterial('draw_insufficient'),
  drawAgreement('draw_agreement'),
  drawFiftyMove('draw_fifty'),
  drawThreefold('draw_threefold');

  const ChessStatus(this.wireName);

  final String wireName;

  bool get isGameOver => this != ChessStatus.playing;

  static ChessStatus fromWire(String? value) {
    return ChessStatus.values.firstWhere(
      (s) => s.wireName == value,
      orElse: () => ChessStatus.playing,
    );
  }
}
