import '../core/models/game_type.dart';
import 'battleship/battleship_engine.dart';
import 'checkers/checkers_engine.dart';
import 'chess/chess_engine.dart';
import 'game_engine.dart';
import 'poker/poker_engine.dart';

/// Фабрика авторитетных движков для всех поддерживаемых игр.
GameEngine createGameEngine(
  GameType type, {
  Map<String, dynamic> options = const <String, dynamic>{},
}) {
  switch (type) {
    case GameType.chess:
      return ChessEngine();
    case GameType.checkers:
      return CheckersEngine();
    case GameType.battleship:
      return BattleshipEngine();
    case GameType.poker:
      final stack = (options['startingStack'] as int?) ?? 1000;
      final blindIncrease = (options['blindIncreaseHands'] as int?) ?? 0;
      return PokerEngine(
        initialStack: stack,
        blindIncreaseHands: blindIncrease,
      );
  }
}
