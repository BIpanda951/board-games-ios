import '../core/models/game_type.dart';
import 'battleship/battleship_engine.dart';
import 'checkers/checkers_engine.dart';
import 'chess/chess_engine.dart';
import 'durak/durak_engine.dart';
import 'durak/durak_models.dart';
import 'game_engine.dart';
import 'munchkin/munchkin_engine.dart';
import 'poker/poker_engine.dart';
import 'uno101/uno101_engine.dart';
import 'uno101/uno101_models.dart';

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
    case GameType.durak:
      final mode = DurakMode.fromWire(options['durakMode'] as String?);
      final deckSize = (options['durakDeckSize'] as int?) ?? 36;
      return DurakEngine(mode: mode, deckSize: deckSize);
    case GameType.uno101:
      final variant = Uno101Variant.fromWire(options['unoVariant'] as String?);
      return Uno101Engine(variant: variant);
    case GameType.munchkin:
      return MunchkinEngine();
  }
}
