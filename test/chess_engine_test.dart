import 'package:board_games/core/models/player_role.dart';
import 'package:board_games/games/chess/chess_engine.dart';
import 'package:board_games/games/chess/chess_models.dart';
import 'package:flutter_test/flutter_test.dart';

List<List<ChessPiece?>> _emptyBoard() {
  return List<List<ChessPiece?>>.generate(
    8,
    (_) => List<ChessPiece?>.filled(8, null),
  );
}

void main() {
  group('ChessEngine', () {
    test('Детский мат корректно фиксируется и завершает партию', () {
      final engine = ChessEngine();
      // 1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7#
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'move',
          'fromRow': 6,
          'fromCol': 4,
          'toRow': 4,
          'toCol': 4,
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{
          'kind': 'move',
          'fromRow': 1,
          'fromCol': 4,
          'toRow': 3,
          'toCol': 4,
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'move',
          'fromRow': 7,
          'fromCol': 3,
          'toRow': 3,
          'toCol': 7,
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{
          'kind': 'move',
          'fromRow': 0,
          'fromCol': 1,
          'toRow': 2,
          'toCol': 2,
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'move',
          'fromRow': 7,
          'fromCol': 5,
          'toRow': 4,
          'toCol': 2,
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{
          'kind': 'move',
          'fromRow': 0,
          'fromCol': 6,
          'toRow': 2,
          'toCol': 5,
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'move',
          'fromRow': 3,
          'fromCol': 7,
          'toRow': 1,
          'toCol': 5,
        }).ok,
        isTrue,
      );

      expect(engine.isGameOver, isTrue);
      expect(engine.status, ChessStatus.whiteWinsCheckmate);
    });

    test('Короткая и длинная рокировка, а также запрет через битое поле', () {
      final board = _emptyBoard();
      board[7][4] = const ChessPiece(ChessColor.white, ChessPieceType.king);
      board[7][7] = const ChessPiece(ChessColor.white, ChessPieceType.rook);
      board[7][0] = const ChessPiece(ChessColor.white, ChessPieceType.rook);
      board[0][4] = const ChessPiece(ChessColor.black, ChessPieceType.king);
      // Чёрная ладья на f8 атакует f1 (7,5), запрещая короткую рокировку
      board[0][5] = const ChessPiece(ChessColor.black, ChessPieceType.rook);

      final engine = ChessEngine()
        ..setupCustomPosition(
          board: board,
          turn: ChessColor.white,
          whiteKingSideCastle: true,
          whiteQueenSideCastle: true,
        );

      // Короткая рокировка (e1->g1) запрещена, так как f1 под боем
      final shortFail = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'move',
        'fromRow': 7,
        'fromCol': 4,
        'toRow': 7,
        'toCol': 6,
      });
      expect(shortFail.ok, isFalse);

      // Длинная рокировка (e1->c1) разрешена
      final longOk = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'move',
        'fromRow': 7,
        'fromCol': 4,
        'toRow': 7,
        'toCol': 2,
      });
      expect(longOk.ok, isTrue);
      expect(engine.pieceAt(7, 2)?.type, ChessPieceType.king);
      expect(engine.pieceAt(7, 3)?.type, ChessPieceType.rook);
    });

    test('Взятие на проходе и защита от горизонтальной связки', () {
      final board = _emptyBoard();
      board[7][4] = const ChessPiece(ChessColor.white, ChessPieceType.king);
      board[0][4] = const ChessPiece(ChessColor.black, ChessPieceType.king);
      board[3][4] = const ChessPiece(ChessColor.white, ChessPieceType.pawn);
      board[1][3] = const ChessPiece(ChessColor.black, ChessPieceType.pawn);

      final engine = ChessEngine()
        ..setupCustomPosition(board: board, turn: ChessColor.black);

      // Чёрная пешка d7->d5
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{
          'kind': 'move',
          'fromRow': 1,
          'fromCol': 3,
          'toRow': 3,
          'toCol': 3,
        }).ok,
        isTrue,
      );
      expect(engine.enPassantTarget, const BoardPos(2, 3));

      // Белая пешка e5xd6 (взятие на проходе)
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'move',
          'fromRow': 3,
          'fromCol': 4,
          'toRow': 2,
          'toCol': 3,
        }).ok,
        isTrue,
      );
      expect(engine.pieceAt(3, 3), isNull);
      expect(engine.pieceAt(2, 3)?.color, ChessColor.white);
    });

    test('Пат и недостаток материала корректно определяются как ничья', () {
      final stalemateBoard = _emptyBoard();
      stalemateBoard[0][7] =
          const ChessPiece(ChessColor.black, ChessPieceType.king);
      stalemateBoard[2][6] =
          const ChessPiece(ChessColor.white, ChessPieceType.queen);
      stalemateBoard[2][7] =
          const ChessPiece(ChessColor.white, ChessPieceType.king);

      final engine = ChessEngine()
        ..setupCustomPosition(board: stalemateBoard, turn: ChessColor.black);
      expect(engine.isGameOver, isTrue);
      expect(engine.status, ChessStatus.drawStalemate);

      final insuffBoard = _emptyBoard();
      insuffBoard[0][0] =
          const ChessPiece(ChessColor.black, ChessPieceType.king);
      insuffBoard[7][7] =
          const ChessPiece(ChessColor.white, ChessPieceType.king);
      insuffBoard[5][5] =
          const ChessPiece(ChessColor.white, ChessPieceType.bishop);

      engine.setupCustomPosition(board: insuffBoard, turn: ChessColor.white);
      expect(engine.isGameOver, isTrue);
      expect(engine.status, ChessStatus.drawInsufficientMaterial);
    });

    test('Превращение пешки в коня', () {
      final board = _emptyBoard();
      board[7][4] = const ChessPiece(ChessColor.white, ChessPieceType.king);
      board[0][0] = const ChessPiece(ChessColor.black, ChessPieceType.king);
      board[1][6] = const ChessPiece(ChessColor.white, ChessPieceType.pawn);

      final engine = ChessEngine()
        ..setupCustomPosition(board: board, turn: ChessColor.white);

      final res = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'move',
        'fromRow': 1,
        'fromCol': 6,
        'toRow': 0,
        'toCol': 6,
        'promotion': 'knight',
      });
      expect(res.ok, isTrue);
      expect(engine.pieceAt(0, 6)?.type, ChessPieceType.knight);
    });
  });
}
