const List<int> kBattleshipFleetLengths = <int>[4, 3, 3, 2, 2, 2, 1, 1, 1, 1];

class GridCell {
  const GridCell(this.row, this.col);

  final int row;
  final int col;

  bool get isValid => row >= 0 && row < 10 && col >= 0 && col < 10;

  @override
  bool operator ==(Object other) =>
      other is GridCell && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);
}

class ShipPlacement {
  const ShipPlacement({
    required this.row,
    required this.col,
    required this.length,
    required this.horizontal,
  });

  final int row;
  final int col;
  final int length;
  final bool horizontal;

  List<GridCell> get cells => List<GridCell>.generate(
        length,
        (i) => GridCell(
          horizontal ? row : row + i,
          horizontal ? col + i : col,
        ),
        growable: false,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'row': row,
        'col': col,
        'length': length,
        'horizontal': horizontal,
      };

  factory ShipPlacement.fromJson(Map<String, dynamic> json) {
    return ShipPlacement(
      row: json['row'] as int,
      col: json['col'] as int,
      length: json['length'] as int,
      horizontal: json['horizontal'] == true,
    );
  }
}

enum CellMark {
  unknown('unknown'),
  miss('miss'),
  hit('hit'),
  sunk('sunk'),
  halo('halo');

  const CellMark(this.wireName);

  final String wireName;

  bool get isRevealed => this != CellMark.unknown;

  static CellMark fromWire(String? value) {
    return CellMark.values.firstWhere(
      (m) => m.wireName == value,
      orElse: () => CellMark.unknown,
    );
  }
}

enum BattleshipPhase {
  setup('setup'),
  battle('battle'),
  finished('finished');

  const BattleshipPhase(this.wireName);

  final String wireName;

  static BattleshipPhase fromWire(String? value) {
    return BattleshipPhase.values.firstWhere(
      (p) => p.wireName == value,
      orElse: () => BattleshipPhase.setup,
    );
  }
}
