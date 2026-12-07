import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../game_engine.dart';
import 'chess_models.dart';

/// Полный авторитетный движок шахмат (8×8).
class ChessEngine implements GameEngine {
  ChessEngine() {
    reset();
  }

  late List<List<ChessPiece?>> _board;
  ChessColor _turn = ChessColor.white;
  ChessColor _hostColor = ChessColor.white;
  ChessStatus _status = ChessStatus.playing;

  bool _whiteKingSideCastle = true;
  bool _whiteQueenSideCastle = true;
  bool _blackKingSideCastle = true;
  bool _blackQueenSideCastle = true;

  BoardPos? _enPassantTarget;
  int _halfMoveClock = 0;
  ChessMove? _lastMove;
  final List<ChessPiece> _capturedByWhite = <ChessPiece>[];
  final List<ChessPiece> _capturedByBlack = <ChessPiece>[];
  final Map<String, int> _positionCounts = <String, int>{};

  @override
  GameType get gameType => GameType.chess;

  @override
  bool get isGameOver => _status.isGameOver;

  ChessColor get turn => _turn;
  ChessColor get hostColor => _hostColor;
  ChessStatus get status => _status;
  BoardPos? get enPassantTarget => _enPassantTarget;
  ChessMove? get lastMove => _lastMove;

  ChessPiece? pieceAt(int row, int col) => _board[row][col];

  ChessColor colorForRole(PlayerRole role) {
    return role == PlayerRole.host ? _hostColor : _hostColor.opposite;
  }

  @override
  void reset({bool swapSides = false}) {
    if (swapSides) {
      _hostColor = _hostColor.opposite;
    } else {
      _hostColor = ChessColor.white;
    }
    _board = List<List<ChessPiece?>>.generate(
      8,
      (_) => List<ChessPiece?>.filled(8, null),
    );

    const backRank = <ChessPieceType>[
      ChessPieceType.rook,
      ChessPieceType.knight,
      ChessPieceType.bishop,
      ChessPieceType.queen,
      ChessPieceType.king,
      ChessPieceType.bishop,
      ChessPieceType.knight,
      ChessPieceType.rook,
    ];

    for (var col = 0; col < 8; col++) {
      _board[0][col] = ChessPiece(ChessColor.black, backRank[col]);
      _board[1][col] = const ChessPiece(ChessColor.black, ChessPieceType.pawn);
      _board[6][col] = const ChessPiece(ChessColor.white, ChessPieceType.pawn);
      _board[7][col] = ChessPiece(ChessColor.white, backRank[col]);
    }

    _turn = ChessColor.white;
    _status = ChessStatus.playing;
    _whiteKingSideCastle = true;
    _whiteQueenSideCastle = true;
    _blackKingSideCastle = true;
    _blackQueenSideCastle = true;
    _enPassantTarget = null;
    _halfMoveClock = 0;
    _lastMove = null;
    _capturedByWhite.clear();
    _capturedByBlack.clear();
    _positionCounts.clear();
    _recordPosition();
  }

  /// Настраивает произвольную позицию (используется в unit-тестах).
  void setupCustomPosition({
    required List<List<ChessPiece?>> board,
    required ChessColor turn,
    bool whiteKingSideCastle = false,
    bool whiteQueenSideCastle = false,
    bool blackKingSideCastle = false,
    bool blackQueenSideCastle = false,
    BoardPos? enPassantTarget,
    int halfMoveClock = 0,
  }) {
    _board = List<List<ChessPiece?>>.generate(
      8,
      (r) => List<ChessPiece?>.from(board[r]),
    );
    _turn = turn;
    _status = ChessStatus.playing;
    _whiteKingSideCastle = whiteKingSideCastle;
    _whiteQueenSideCastle = whiteQueenSideCastle;
    _blackKingSideCastle = blackKingSideCastle;
    _blackQueenSideCastle = blackQueenSideCastle;
    _enPassantTarget = enPassantTarget;
    _halfMoveClock = halfMoveClock;
    _lastMove = null;
    _capturedByWhite.clear();
    _capturedByBlack.clear();
    _positionCounts.clear();
    _recordPosition();
    _evaluateEndConditions();
  }

  @override
  void applyDrawAgreement() {
    if (!isGameOver) {
      _status = ChessStatus.drawAgreement;
    }
  }

  @override
  void applyResign(PlayerRole actor) {
    if (isGameOver) {
      return;
    }
    final actorColor = colorForRole(actor);
    _status = actorColor == ChessColor.white
        ? ChessStatus.blackWinsResign
        : ChessStatus.whiteWinsResign;
  }

  @override
  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action) {
    if (isGameOver) {
      return const ActionResult.rejected('Партия уже завершена.');
    }
    if (colorForRole(actor) != _turn) {
      return const ActionResult.rejected('Сейчас ход соперника.');
    }
    if (action['kind'] != 'move') {
      return const ActionResult.rejected('Неизвестное действие.');
    }

    final fromRow = action['fromRow'];
    final fromCol = action['fromCol'];
    final toRow = action['toRow'];
    final toCol = action['toCol'];
    if (fromRow is! int || fromCol is! int || toRow is! int || toCol is! int) {
      return const ActionResult.rejected('Некорректные координаты хода.');
    }

    final from = BoardPos(fromRow, fromCol);
    final to = BoardPos(toRow, toCol);
    if (!from.isValid || !to.isValid) {
      return const ActionResult.rejected('Клетка за пределами доски.');
    }

    final promoWire = action['promotion'] as String?;
    final requestedPromo =
        promoWire != null ? ChessPieceType.fromWire(promoWire) : null;

    final legalMoves = generateLegalMoves(_turn);
    final matching = legalMoves.where(
      (m) => m.from == from && m.to == to,
    );
    if (matching.isEmpty) {
      return const ActionResult.rejected('Этот ход запрещён правилами.');
    }

    ChessMove chosen;
    if (matching.length == 1 && matching.first.promotion == null) {
      chosen = matching.first;
    } else {
      final promoType = requestedPromo ?? ChessPieceType.queen;
      if (promoType == ChessPieceType.king ||
          promoType == ChessPieceType.pawn) {
        return const ActionResult.rejected('Нельзя превратить пешку в эту фигуру.');
      }
      chosen = matching.firstWhere(
        (m) => m.promotion == promoType,
        orElse: () => matching.first,
      );
    }

    _executeMove(chosen);
    return const ActionResult.ok();
  }

  void _executeMove(ChessMove move) {
    final moving = _board[move.from.row][move.from.col]!;
    ChessPiece? captured = _board[move.to.row][move.to.col];

    if (move.isEnPassant) {
      final capRow = moving.color == ChessColor.white
          ? move.to.row + 1
          : move.to.row - 1;
      captured = _board[capRow][move.to.col];
      _board[capRow][move.to.col] = null;
    }

    if (captured != null) {
      if (moving.color == ChessColor.white) {
        _capturedByWhite.add(captured);
      } else {
        _capturedByBlack.add(captured);
      }
    }

    _board[move.from.row][move.from.col] = null;
    _board[move.to.row][move.to.col] = move.promotion != null
        ? ChessPiece(moving.color, move.promotion!)
        : moving;

    if (move.isCastling) {
      final row = move.from.row;
      if (move.to.col == 6) {
        _board[row][5] = _board[row][7];
        _board[row][7] = null;
      } else if (move.to.col == 2) {
        _board[row][3] = _board[row][0];
        _board[row][0] = null;
      }
    }

    // Обновление прав рокировки
    if (moving.type == ChessPieceType.king) {
      if (moving.color == ChessColor.white) {
        _whiteKingSideCastle = false;
        _whiteQueenSideCastle = false;
      } else {
        _blackKingSideCastle = false;
        _blackQueenSideCastle = false;
      }
    }
    if (moving.type == ChessPieceType.rook) {
      if (move.from == const BoardPos(7, 7)) _whiteKingSideCastle = false;
      if (move.from == const BoardPos(7, 0)) _whiteQueenSideCastle = false;
      if (move.from == const BoardPos(0, 7)) _blackKingSideCastle = false;
      if (move.from == const BoardPos(0, 0)) _blackQueenSideCastle = false;
    }
    if (captured != null && captured.type == ChessPieceType.rook) {
      if (move.to == const BoardPos(7, 7)) _whiteKingSideCastle = false;
      if (move.to == const BoardPos(7, 0)) _whiteQueenSideCastle = false;
      if (move.to == const BoardPos(0, 7)) _blackKingSideCastle = false;
      if (move.to == const BoardPos(0, 0)) _blackQueenSideCastle = false;
    }

    // Взятие на проходе
    if (moving.type == ChessPieceType.pawn &&
        (move.to.row - move.from.row).abs() == 2) {
      _enPassantTarget = BoardPos(
        (move.from.row + move.to.row) ~/ 2,
        move.from.col,
      );
    } else {
      _enPassantTarget = null;
    }

    // Счётчик 50 ходов
    if (moving.type == ChessPieceType.pawn || captured != null) {
      _halfMoveClock = 0;
    } else {
      _halfMoveClock += 1;
    }

    _lastMove = move;
    _turn = _turn.opposite;
    _recordPosition();
    _evaluateEndConditions();
  }

  void _recordPosition() {
    final key = _canonicalKey();
    _positionCounts[key] = (_positionCounts[key] ?? 0) + 1;
  }

  String _canonicalKey() {
    final buf = StringBuffer();
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final p = _board[r][c];
        if (p == null) {
          buf.write('.');
        } else {
          buf.write(p.color == ChessColor.white ? 'w' : 'b');
          buf.write(p.type.wireName[0]);
          if (p.type == ChessPieceType.knight) buf.write('n');
        }
      }
    }
    buf.write('|${_turn.wireName}|');
    buf.write(_whiteKingSideCastle ? 'K' : '');
    buf.write(_whiteQueenSideCastle ? 'Q' : '');
    buf.write(_blackKingSideCastle ? 'k' : '');
    buf.write(_blackQueenSideCastle ? 'q' : '');
    buf.write('|${_enPassantTarget?.key ?? '-'}');
    return buf.toString();
  }

  void _evaluateEndConditions() {
    final legal = generateLegalMoves(_turn);
    if (legal.isEmpty) {
      if (isKingInCheck(_turn)) {
        _status = _turn == ChessColor.white
            ? ChessStatus.blackWinsCheckmate
            : ChessStatus.whiteWinsCheckmate;
      } else {
        _status = ChessStatus.drawStalemate;
      }
      return;
    }
    if (_hasInsufficientMaterial()) {
      _status = ChessStatus.drawInsufficientMaterial;
      return;
    }
    if (_halfMoveClock >= 100) {
      _status = ChessStatus.drawFiftyMove;
      return;
    }
    if ((_positionCounts[_canonicalKey()] ?? 0) >= 3) {
      _status = ChessStatus.drawThreefold;
      return;
    }
  }

  bool _hasInsufficientMaterial() {
    final minors = <(ChessColor, ChessPieceType, int, int)>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final p = _board[r][c];
        if (p == null || p.type == ChessPieceType.king) {
          continue;
        }
        if (p.type == ChessPieceType.pawn ||
            p.type == ChessPieceType.rook ||
            p.type == ChessPieceType.queen) {
          return false;
        }
        minors.add((p.color, p.type, r, c));
      }
    }
    if (minors.isEmpty) {
      return true; // K vs K
    }
    if (minors.length == 1) {
      return true; // K+B vs K или K+N vs K
    }
    if (minors.length == 2 &&
        minors[0].$2 == ChessPieceType.bishop &&
        minors[1].$2 == ChessPieceType.bishop &&
        minors[0].$1 != minors[1].$1) {
      final sq0 = (minors[0].$3 + minors[0].$4) % 2;
      final sq1 = (minors[1].$3 + minors[1].$4) % 2;
      return sq0 == sq1; // Разноцветные короли + однопольные слоны
    }
    return false;
  }

  bool isKingInCheck(ChessColor color) {
    final kingPos = _findKing(_board, color);
    if (kingPos == null) {
      return false;
    }
    return _isSquareAttacked(_board, kingPos, color.opposite);
  }

  List<ChessMove> generateLegalMoves(ChessColor color) {
    final pseudo = _generatePseudoLegalMoves(color);
    final legal = <ChessMove>[];
    for (final move in pseudo) {
      if (_isMoveKingSafe(move, color)) {
        legal.add(move);
      }
    }
    return legal;
  }

  List<ChessMove> _generatePseudoLegalMoves(ChessColor color) {
    final moves = <ChessMove>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final piece = _board[r][c];
        if (piece == null || piece.color != color) {
          continue;
        }
        final from = BoardPos(r, c);
        switch (piece.type) {
          case ChessPieceType.pawn:
            _addPawnMoves(from, color, moves);
          case ChessPieceType.knight:
            _addStepMoves(from, color, moves, const <(int, int)>[
              (-2, -1),
              (-2, 1),
              (-1, -2),
              (-1, 2),
              (1, -2),
              (1, 2),
              (2, -1),
              (2, 1),
            ]);
          case ChessPieceType.bishop:
            _addSlideMoves(from, color, moves, const <(int, int)>[
              (-1, -1),
              (-1, 1),
              (1, -1),
              (1, 1),
            ]);
          case ChessPieceType.rook:
            _addSlideMoves(from, color, moves, const <(int, int)>[
              (-1, 0),
              (1, 0),
              (0, -1),
              (0, 1),
            ]);
          case ChessPieceType.queen:
            _addSlideMoves(from, color, moves, const <(int, int)>[
              (-1, -1),
              (-1, 1),
              (1, -1),
              (1, 1),
              (-1, 0),
              (1, 0),
              (0, -1),
              (0, 1),
            ]);
          case ChessPieceType.king:
            _addStepMoves(from, color, moves, const <(int, int)>[
              (-1, -1),
              (-1, 0),
              (-1, 1),
              (0, -1),
              (0, 1),
              (1, -1),
              (1, 0),
              (1, 1),
            ]);
            _addCastlingMoves(from, color, moves);
        }
      }
    }
    return moves;
  }

  void _addPawnMoves(
    BoardPos from,
    ChessColor color,
    List<ChessMove> moves,
  ) {
    final dir = color == ChessColor.white ? -1 : 1;
    final startRow = color == ChessColor.white ? 6 : 1;
    final promoRow = color == ChessColor.white ? 0 : 7;

    final oneRow = from.row + dir;
    if (oneRow >= 0 && oneRow < 8 && _board[oneRow][from.col] == null) {
      if (oneRow == promoRow) {
        for (final promo in const <ChessPieceType>[
          ChessPieceType.queen,
          ChessPieceType.rook,
          ChessPieceType.bishop,
          ChessPieceType.knight,
        ]) {
          moves.add(
            ChessMove(
              from: from,
              to: BoardPos(oneRow, from.col),
              promotion: promo,
            ),
          );
        }
      } else {
        moves.add(ChessMove(from: from, to: BoardPos(oneRow, from.col)));
        final twoRow = from.row + dir * 2;
        if (from.row == startRow && _board[twoRow][from.col] == null) {
          moves.add(ChessMove(from: from, to: BoardPos(twoRow, from.col)));
        }
      }
    }

    for (final dc in const <int>[-1, 1]) {
      final nc = from.col + dc;
      if (nc < 0 || nc >= 8 || oneRow < 0 || oneRow >= 8) {
        continue;
      }
      final target = BoardPos(oneRow, nc);
      final enemy = _board[oneRow][nc];
      if (enemy != null && enemy.color != color) {
        if (oneRow == promoRow) {
          for (final promo in const <ChessPieceType>[
            ChessPieceType.queen,
            ChessPieceType.rook,
            ChessPieceType.bishop,
            ChessPieceType.knight,
          ]) {
            moves.add(ChessMove(from: from, to: target, promotion: promo));
          }
        } else {
          moves.add(ChessMove(from: from, to: target));
        }
      } else if (_enPassantTarget != null && _enPassantTarget == target) {
        final epPawn = _board[from.row][nc];
        if (epPawn != null &&
            epPawn.color != color &&
            epPawn.type == ChessPieceType.pawn) {
          moves.add(ChessMove(from: from, to: target, isEnPassant: true));
        }
      }
    }
  }

  void _addStepMoves(
    BoardPos from,
    ChessColor color,
    List<ChessMove> moves,
    List<(int, int)> deltas,
  ) {
    for (final (dr, dc) in deltas) {
      final nr = from.row + dr;
      final nc = from.col + dc;
      if (nr < 0 || nr >= 8 || nc < 0 || nc >= 8) {
        continue;
      }
      final target = _board[nr][nc];
      if (target == null || target.color != color) {
        moves.add(ChessMove(from: from, to: BoardPos(nr, nc)));
      }
    }
  }

  void _addSlideMoves(
    BoardPos from,
    ChessColor color,
    List<ChessMove> moves,
    List<(int, int)> dirs,
  ) {
    for (final (dr, dc) in dirs) {
      var nr = from.row + dr;
      var nc = from.col + dc;
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final target = _board[nr][nc];
        if (target == null) {
          moves.add(ChessMove(from: from, to: BoardPos(nr, nc)));
        } else {
          if (target.color != color) {
            moves.add(ChessMove(from: from, to: BoardPos(nr, nc)));
          }
          break;
        }
        nr += dr;
        nc += dc;
      }
    }
  }

  void _addCastlingMoves(
    BoardPos from,
    ChessColor color,
    List<ChessMove> moves,
  ) {
    final row = color == ChessColor.white ? 7 : 0;
    if (from.row != row || from.col != 4) {
      return;
    }
    if (_isSquareAttacked(_board, from, color.opposite)) {
      return;
    }

    final canKingSide =
        color == ChessColor.white ? _whiteKingSideCastle : _blackKingSideCastle;
    final canQueenSide = color == ChessColor.white
        ? _whiteQueenSideCastle
        : _blackQueenSideCastle;

    if (canKingSide) {
      final rook = _board[row][7];
      if (rook != null &&
          rook.color == color &&
          rook.type == ChessPieceType.rook &&
          _board[row][5] == null &&
          _board[row][6] == null &&
          !_isSquareAttacked(_board, BoardPos(row, 5), color.opposite) &&
          !_isSquareAttacked(_board, BoardPos(row, 6), color.opposite)) {
        moves.add(
          ChessMove(
            from: from,
            to: BoardPos(row, 6),
            isCastling: true,
          ),
        );
      }
    }

    if (canQueenSide) {
      final rook = _board[row][0];
      if (rook != null &&
          rook.color == color &&
          rook.type == ChessPieceType.rook &&
          _board[row][3] == null &&
          _board[row][2] == null &&
          _board[row][1] == null &&
          !_isSquareAttacked(_board, BoardPos(row, 3), color.opposite) &&
          !_isSquareAttacked(_board, BoardPos(row, 2), color.opposite)) {
        moves.add(
          ChessMove(
            from: from,
            to: BoardPos(row, 2),
            isCastling: true,
          ),
        );
      }
    }
  }

  bool _isMoveKingSafe(ChessMove move, ChessColor color) {
    final copy = List<List<ChessPiece?>>.generate(
      8,
      (r) => List<ChessPiece?>.from(_board[r]),
    );
    final moving = copy[move.from.row][move.from.col]!;
    if (move.isEnPassant) {
      final capRow = moving.color == ChessColor.white
          ? move.to.row + 1
          : move.to.row - 1;
      copy[capRow][move.to.col] = null;
    }
    copy[move.from.row][move.from.col] = null;
    copy[move.to.row][move.to.col] = move.promotion != null
        ? ChessPiece(moving.color, move.promotion!)
        : moving;
    if (move.isCastling) {
      final row = move.from.row;
      if (move.to.col == 6) {
        copy[row][5] = copy[row][7];
        copy[row][7] = null;
      } else if (move.to.col == 2) {
        copy[row][3] = copy[row][0];
        copy[row][0] = null;
      }
    }
    final kingPos = _findKing(copy, color);
    if (kingPos == null) {
      return false;
    }
    return !_isSquareAttacked(copy, kingPos, color.opposite);
  }

  BoardPos? _findKing(List<List<ChessPiece?>> board, ChessColor color) {
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final p = board[r][c];
        if (p != null && p.color == color && p.type == ChessPieceType.king) {
          return BoardPos(r, c);
        }
      }
    }
    return null;
  }

  bool _isSquareAttacked(
    List<List<ChessPiece?>> board,
    BoardPos sq,
    ChessColor byColor,
  ) {
    // Пешки
    final pawnAttackFromRow =
        byColor == ChessColor.white ? sq.row + 1 : sq.row - 1;
    if (pawnAttackFromRow >= 0 && pawnAttackFromRow < 8) {
      for (final dc in const <int>[-1, 1]) {
        final nc = sq.col + dc;
        if (nc >= 0 && nc < 8) {
          final p = board[pawnAttackFromRow][nc];
          if (p != null &&
              p.color == byColor &&
              p.type == ChessPieceType.pawn) {
            return true;
          }
        }
      }
    }

    // Кони
    const knightDeltas = <(int, int)>[
      (-2, -1),
      (-2, 1),
      (-1, -2),
      (-1, 2),
      (1, -2),
      (1, 2),
      (2, -1),
      (2, 1),
    ];
    for (final (dr, dc) in knightDeltas) {
      final nr = sq.row + dr;
      final nc = sq.col + dc;
      if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = board[nr][nc];
        if (p != null &&
            p.color == byColor &&
            p.type == ChessPieceType.knight) {
          return true;
        }
      }
    }

    // Король
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = sq.row + dr;
        final nc = sq.col + dc;
        if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
          final p = board[nr][nc];
          if (p != null &&
              p.color == byColor &&
              p.type == ChessPieceType.king) {
            return true;
          }
        }
      }
    }

    // Диагонали (слон / ферзь)
    const diagDirs = <(int, int)>[(-1, -1), (-1, 1), (1, -1), (1, 1)];
    for (final (dr, dc) in diagDirs) {
      var nr = sq.row + dr;
      var nc = sq.col + dc;
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = board[nr][nc];
        if (p != null) {
          if (p.color == byColor &&
              (p.type == ChessPieceType.bishop ||
                  p.type == ChessPieceType.queen)) {
            return true;
          }
          break;
        }
        nr += dr;
        nc += dc;
      }
    }

    // Линии (ладья / ферзь)
    const orthoDirs = <(int, int)>[(-1, 0), (1, 0), (0, -1), (0, 1)];
    for (final (dr, dc) in orthoDirs) {
      var nr = sq.row + dr;
      var nc = sq.col + dc;
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = board[nr][nc];
        if (p != null) {
          if (p.color == byColor &&
              (p.type == ChessPieceType.rook ||
                  p.type == ChessPieceType.queen)) {
            return true;
          }
          break;
        }
        nr += dr;
        nc += dc;
      }
    }

    return false;
  }

  String russianStatusText(ChessColor viewerColor) {
    switch (_status) {
      case ChessStatus.playing:
        final myTurn = viewerColor == _turn;
        final checkSuffix = isKingInCheck(_turn) ? ' • ШАХ!' : '';
        return (myTurn ? 'Ваш ход (${_turn.russianTitle})' : 'Ход соперника (${_turn.russianTitle})') +
            checkSuffix;
      case ChessStatus.whiteWinsCheckmate:
        return 'Мат! Победили белые';
      case ChessStatus.blackWinsCheckmate:
        return 'Мат! Победили чёрные';
      case ChessStatus.whiteWinsResign:
        return 'Победа белых (соперник сдался)';
      case ChessStatus.blackWinsResign:
        return 'Победа чёрных (соперник сдался)';
      case ChessStatus.drawStalemate:
        return 'Пат — ничья';
      case ChessStatus.drawInsufficientMaterial:
        return 'Ничья (недостаточно фигур для мата)';
      case ChessStatus.drawAgreement:
        return 'Ничья по соглашению';
      case ChessStatus.drawFiftyMove:
        return 'Ничья (правило 50 ходов)';
      case ChessStatus.drawThreefold:
        return 'Ничья (троекратное повторение позиции)';
    }
  }

  @override
  Map<String, dynamic> serializeForRole(PlayerRole viewer) {
    final viewerColor = colorForRole(viewer);
    final legalMovesByOrigin = <String, List<Map<String, dynamic>>>{};
    if (!isGameOver) {
      final legal = generateLegalMoves(_turn);
      for (final m in legal) {
        legalMovesByOrigin.putIfAbsent(m.from.key, () => <Map<String, dynamic>>[]);
        legalMovesByOrigin[m.from.key]!.add(<String, dynamic>{
          'toRow': m.to.row,
          'toCol': m.to.col,
          if (m.promotion != null) 'promotion': m.promotion!.wireName,
        });
      }
    }

    return <String, dynamic>{
      'board': _board
          .map(
            (row) => row
                .map((p) => p?.toJson())
                .toList(growable: false),
          )
          .toList(growable: false),
      'turn': _turn.wireName,
      'myColor': viewerColor.wireName,
      'status': _status.wireName,
      'statusText': russianStatusText(viewerColor),
      'isGameOver': isGameOver,
      'inCheckColor': isKingInCheck(_turn) ? _turn.wireName : null,
      'lastMove': _lastMove?.toJson(),
      'capturedByWhite':
          _capturedByWhite.map((p) => p.toJson()).toList(growable: false),
      'capturedByBlack':
          _capturedByBlack.map((p) => p.toJson()).toList(growable: false),
      'legalMoves': legalMovesByOrigin,
    };
  }
}
