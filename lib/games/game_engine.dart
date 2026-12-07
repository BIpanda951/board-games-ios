import '../core/models/game_type.dart';
import '../core/models/player_role.dart';

/// Результат применения хода на авторитетном хосте.
class ActionResult {
  const ActionResult.ok()
      : ok = true,
        error = null;

  const ActionResult.rejected(this.error) : ok = false;

  final bool ok;
  final String? error;
}

/// Базовый интерфейс авторитетного игрового движка.
abstract class GameEngine {
  GameType get gameType;

  bool get isGameOver;

  void reset({bool swapSides = false});

  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action);

  void applyDrawAgreement();

  void applyResign(PlayerRole actor);

  Map<String, dynamic> serializeForRole(PlayerRole viewer);
}
