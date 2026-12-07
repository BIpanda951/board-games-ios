import 'dart:math';

import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../game_engine.dart';
import 'one_hundred_one_engine.dart';
import 'uno101_models.dart';
import 'uno_engine.dart';

/// Единый движок-фасад для игры «UNO и 101» (выбор режима в лобби).
class Uno101Engine implements GameEngine {
  Uno101Engine({
    Random? random,
    Uno101Variant variant = Uno101Variant.uno,
  })  : variant = variant,
        _inner = variant == Uno101Variant.oneHundredOne
            ? OneHundredOneEngine(random: random)
            : UnoEngine(random: random);

  final Uno101Variant variant;
  final GameEngine _inner;

  @override
  GameType get gameType => GameType.uno101;

  @override
  bool get isGameOver => _inner.isGameOver;

  @override
  void reset({bool swapSides = false}) => _inner.reset(swapSides: swapSides);

  @override
  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action) =>
      _inner.applyAction(actor, action);

  @override
  void applyDrawAgreement() => _inner.applyDrawAgreement();

  @override
  void applyResign(PlayerRole actor) => _inner.applyResign(actor);

  @override
  Map<String, dynamic> serializeForRole(PlayerRole viewer) =>
      _inner.serializeForRole(viewer);
}
