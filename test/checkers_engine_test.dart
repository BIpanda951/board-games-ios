import 'package:board_games/core/models/player_role.dart';
import 'package:board_games/games/checkers/checkers_engine.dart';
import 'package:board_games/games/checkers/checkers_models.dart';
import 'package:flutter_test/flutter_test.dart';

List<List<CheckerPiece?>> _emptyBoard() {
  return List<List<CheckerPiece?>>.generate(
    8,
    (_) => List<CheckerPiece?>.filled(8, null),
  );
}

void main() {
  group('CheckersEngine (Русские шашки)', () {
    test('Обязательное взятие запрещает тихий ход и поддерживает бой назад', () {
      final board = _emptyBoard();
      board[4][3] = const CheckerPiece(CheckerColor.white);
      // Чёрная шашка сзади справа от белой
      board[5][4] = const CheckerPiece(CheckerColor.black);
      board[0][1] = const CheckerPiece(CheckerColor.black);

      final engine = CheckersEngine()
        ..setupCustomPosition(board: board, turn: CheckerColor.white);

      // Тихий ход вперёд (4,3)->(3,2) должен быть отклонён
      final quiet = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'step',
        'fromRow': 4,
        'fromCol': 3,
        'toRow': 3,
        'toCol': 2,
      });
      expect(quiet.ok, isFalse);

      // Бой назад (4,3)->(6,5) разрешён
      final cap = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'step',
        'fromRow': 4,
        'fromCol': 3,
        'toRow': 6,
        'toCol': 5,
      });
      expect(cap.ok, isTrue);
      expect(engine.pieceAt(5, 4), isNull);
      expect(engine.turn, CheckerColor.black);
    });

    test('Превращение в дамку в процессе серии и продолжение боя как дамка', () {
      final board = _emptyBoard();
      board[2][1] = const CheckerPiece(CheckerColor.white);
      board[1][2] = const CheckerPiece(CheckerColor.black);
      // После взятия на (0,3) белая становится дамкой и должна срубить (3,6) по диагонали!
      board[3][6] = const CheckerPiece(CheckerColor.black);

      final engine = CheckersEngine()
        ..setupCustomPosition(board: board, turn: CheckerColor.white);

      // Первый удар: (2,1) -> (0,3), превращение в дамку и продолжение серии!
      final first = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'step',
        'fromRow': 2,
        'fromCol': 1,
        'toRow': 0,
        'toCol': 3,
      });
      expect(first.ok, isTrue);
      expect(engine.pieceAt(0, 3)?.isKing, isTrue);
      expect(engine.turn, CheckerColor.white); // Ход продолжается!
      expect(engine.activeChainPos, const CheckerPos(0, 3));

      // Второй удар дальнобойной дамкой: (0,3) -> (4,7) через (3,6)
      final second = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'step',
        'fromRow': 0,
        'fromCol': 3,
        'toRow': 4,
        'toCol': 7,
      });
      expect(second.ok, isTrue);
      expect(engine.isGameOver, isTrue);
      expect(engine.status, CheckersStatus.whiteWins);
    });

    test('Дальнобойная дамка обязана приземлиться на клетку с продолжением боя', () {
      final board = _emptyBoard();
      // Дамка на (7,0) рубит чёрную на (4,3), за ней пустые (3,4), (2,5), (1,6), (0,7).
      // Но с (2,5) можно сразу срубить вторую чёрную на (1,4)!
      board[7][0] = const CheckerPiece(CheckerColor.white, isKing: true);
      board[4][3] = const CheckerPiece(CheckerColor.black);
      board[1][4] = const CheckerPiece(CheckerColor.black);

      final engine = CheckersEngine()
        ..setupCustomPosition(board: board, turn: CheckerColor.white);

      // Остановка на (3,4) запрещена, так как есть продолжение через (2,5)
      final badLanding = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'step',
        'fromRow': 7,
        'fromCol': 0,
        'toRow': 3,
        'toCol': 4,
      });
      expect(badLanding.ok, isFalse);

      // Приземление на (2,5) разрешено и оставляет ход за белыми
      final goodLanding = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'step',
        'fromRow': 7,
        'fromCol': 0,
        'toRow': 2,
        'toCol': 5,
      });
      expect(goodLanding.ok, isTrue);
      expect(engine.activeChainPos, const CheckerPos(2, 5));

      // Завершаем серию: (2,5) -> (0,3)
      final finish = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'step',
        'fromRow': 2,
        'fromCol': 5,
        'toRow': 0,
        'toCol': 3,
      });
      expect(finish.ok, isTrue);
      expect(engine.isGameOver, isTrue);
      expect(engine.status, CheckersStatus.whiteWins);
    });
  });
}
