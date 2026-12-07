import 'dart:math';

import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../game_engine.dart';
import 'battleship_models.dart';

class _FleetBoard {
  _FleetBoard()
      : marks = List<List<CellMark>>.generate(
          10,
          (_) => List<CellMark>.filled(10, CellMark.unknown),
        );

  List<ShipPlacement> ships = <ShipPlacement>[];
  bool ready = false;
  final List<List<CellMark>> marks;
  final Set<int> sunkShipIndices = <int>{};

  void reset() {
    ships = <ShipPlacement>[];
    ready = false;
    sunkShipIndices.clear();
    for (var r = 0; r < 10; r++) {
      for (var c = 0; c < 10; c++) {
        marks[r][c] = CellMark.unknown;
      }
    }
  }
}

/// Полный авторитетный движок «Морского боя» (10×10, флот 4-3-3-2-2-2-1-1-1-1).
class BattleshipEngine implements GameEngine {
  BattleshipEngine() {
    reset();
  }

  final _FleetBoard _hostBoard = _FleetBoard();
  final _FleetBoard _guestBoard = _FleetBoard();

  BattleshipPhase _phase = BattleshipPhase.setup;
  PlayerRole _startingPlayer = PlayerRole.host;
  PlayerRole _turn = PlayerRole.host;
  PlayerRole? _winner;
  bool _endedByResign = false;
  GridCell? _lastShot;

  @override
  GameType get gameType => GameType.battleship;

  @override
  bool get isGameOver => _phase == BattleshipPhase.finished;

  BattleshipPhase get phase => _phase;
  PlayerRole get turn => _turn;
  PlayerRole? get winner => _winner;

  @override
  void reset({bool swapSides = false}) {
    _startingPlayer = swapSides ? _startingPlayer.opposite : PlayerRole.host;
    _hostBoard.reset();
    _guestBoard.reset();
    _phase = BattleshipPhase.setup;
    _turn = _startingPlayer;
    _winner = null;
    _endedByResign = false;
    _lastShot = null;
  }

  @override
  void applyDrawAgreement() {
    // В морском бое ничья не используется стандартно, но поддерживаем протокол безопасно.
    if (!isGameOver) {
      _phase = BattleshipPhase.finished;
      _winner = null;
    }
  }

  @override
  void applyResign(PlayerRole actor) {
    if (isGameOver) {
      return;
    }
    _phase = BattleshipPhase.finished;
    _winner = actor.opposite;
    _endedByResign = true;
  }

  _FleetBoard _boardOf(PlayerRole role) =>
      role == PlayerRole.host ? _hostBoard : _guestBoard;

  /// Валидирует полную расстановку флота (4-3-3-2-2-2-1-1-1-1, запрет касания).
  static String? validateFleet(List<ShipPlacement> ships) {
    if (ships.length != kBattleshipFleetLengths.length) {
      return 'Нужно расставить ровно 10 кораблей.';
    }

    final expectedCounts = <int, int>{4: 1, 3: 2, 2: 3, 1: 4};
    final actualCounts = <int, int>{};
    for (final s in ships) {
      if (s.length < 1 || s.length > 4) {
        return 'Некорректная длина корабля.';
      }
      actualCounts[s.length] = (actualCounts[s.length] ?? 0) + 1;
    }
    for (final entry in expectedCounts.entries) {
      if ((actualCounts[entry.key] ?? 0) != entry.value) {
        return 'Состав флота должен быть 4-3-3-2-2-2-1-1-1-1.';
      }
    }

    // Матрица занятости: хранит индекс корабля (0..9)
    final owner = List<List<int>>.generate(10, (_) => List<int>.filled(10, -1));
    for (var idx = 0; idx < ships.length; idx++) {
      final ship = ships[idx];
      for (final cell in ship.cells) {
        if (!cell.isValid) {
          return 'Корабль выходит за пределы поля 10×10.';
        }
        if (owner[cell.row][cell.col] != -1) {
          return 'Корабли не могут пересекаться.';
        }
        owner[cell.row][cell.col] = idx;
      }
    }

    // Проверка касания (включая диагонали)
    for (var idx = 0; idx < ships.length; idx++) {
      for (final cell in ships[idx].cells) {
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            final nr = cell.row + dr;
            final nc = cell.col + dc;
            if (nr >= 0 && nr < 10 && nc >= 0 && nc < 10) {
              final neighbor = owner[nr][nc];
              if (neighbor != -1 && neighbor != idx) {
                return 'Корабли не могут касаться друг друга даже углами.';
              }
            }
          }
        }
      }
    }

    return null;
  }

  /// Проверяет, можно ли добавить один корабль к частичному списку без касания.
  static bool canPlaceShip(
    List<ShipPlacement> existing,
    ShipPlacement candidate,
  ) {
    final occupied = <GridCell>{};
    for (final s in existing) {
      occupied.addAll(s.cells);
    }
    for (final cell in candidate.cells) {
      if (!cell.isValid) {
        return false;
      }
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          final check = GridCell(cell.row + dr, cell.col + dc);
          if (occupied.contains(check)) {
            return false;
          }
        }
      }
    }
    return true;
  }

  /// Генерирует корректную случайную расстановку флота 4-3-3-2-2-2-1-1-1-1.
  static List<ShipPlacement> autoPlaceFleet([Random? random]) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < 200; attempt++) {
      final placed = <ShipPlacement>[];
      var failed = false;
      for (final len in kBattleshipFleetLengths) {
        final candidates = <ShipPlacement>[];
        for (var r = 0; r < 10; r++) {
          for (var c = 0; c < 10; c++) {
            for (final horiz in const <bool>[true, false]) {
              final ship = ShipPlacement(
                row: r,
                col: c,
                length: len,
                horizontal: horiz,
              );
              if (canPlaceShip(placed, ship)) {
                candidates.add(ship);
              }
            }
          }
        }
        if (candidates.isEmpty) {
          failed = true;
          break;
        }
        placed.add(candidates[rng.nextInt(candidates.length)]);
      }
      if (!failed && validateFleet(placed) == null) {
        return placed;
      }
    }
    // Детерминированный резервный вариант
    return const <ShipPlacement>[
      ShipPlacement(row: 0, col: 0, length: 4, horizontal: true),
      ShipPlacement(row: 2, col: 0, length: 3, horizontal: true),
      ShipPlacement(row: 2, col: 5, length: 3, horizontal: true),
      ShipPlacement(row: 4, col: 0, length: 2, horizontal: true),
      ShipPlacement(row: 4, col: 4, length: 2, horizontal: true),
      ShipPlacement(row: 4, col: 8, length: 2, horizontal: true),
      ShipPlacement(row: 6, col: 0, length: 1, horizontal: true),
      ShipPlacement(row: 6, col: 2, length: 1, horizontal: true),
      ShipPlacement(row: 6, col: 4, length: 1, horizontal: true),
      ShipPlacement(row: 6, col: 6, length: 1, horizontal: true),
    ];
  }

  @override
  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action) {
    if (isGameOver) {
      return const ActionResult.rejected('Партия уже завершена.');
    }

    final kind = action['kind'];
    if (kind == 'place_fleet') {
      if (_phase != BattleshipPhase.setup) {
        return const ActionResult.rejected('Расстановка уже завершена.');
      }
      final rawShips = action['ships'];
      if (rawShips is! List<dynamic>) {
        return const ActionResult.rejected('Некорректный список кораблей.');
      }
      final parsed = <ShipPlacement>[];
      try {
        for (final item in rawShips) {
          parsed.add(ShipPlacement.fromJson(item as Map<String, dynamic>));
        }
      } catch (_) {
        return const ActionResult.rejected('Ошибка данных кораблей.');
      }

      final error = validateFleet(parsed);
      if (error != null) {
        return ActionResult.rejected(error);
      }

      final myBoard = _boardOf(actor);
      myBoard.ships = parsed;
      myBoard.ready = true;

      if (_hostBoard.ready && _guestBoard.ready) {
        _phase = BattleshipPhase.battle;
        _turn = _startingPlayer;
      }
      return const ActionResult.ok();
    }

    if (kind == 'fire') {
      if (_phase != BattleshipPhase.battle) {
        return const ActionResult.rejected('Сначала оба игрока должны расставить флот.');
      }
      if (actor != _turn) {
        return const ActionResult.rejected('Сейчас ход соперника.');
      }
      final row = action['row'];
      final col = action['col'];
      if (row is! int || col is! int) {
        return const ActionResult.rejected('Некорректные координаты выстрела.');
      }
      final targetCell = GridCell(row, col);
      if (!targetCell.isValid) {
        return const ActionResult.rejected('Клетка за пределами поля.');
      }

      final enemyBoard = _boardOf(actor.opposite);
      if (enemyBoard.marks[row][col].isRevealed) {
        return const ActionResult.rejected('Сюда уже стреляли.');
      }

      _lastShot = targetCell;
      final hitShipIdx = _findShipIndexAt(enemyBoard.ships, targetCell);
      if (hitShipIdx == -1) {
        enemyBoard.marks[row][col] = CellMark.miss;
        _turn = actor.opposite;
        return const ActionResult.ok();
      }

      // Попадание!
      enemyBoard.marks[row][col] = CellMark.hit;
      final hitShip = enemyBoard.ships[hitShipIdx];
      final allHit = hitShip.cells.every(
        (c) =>
            enemyBoard.marks[c.row][c.col] == CellMark.hit ||
            enemyBoard.marks[c.row][c.col] == CellMark.sunk,
      );

      if (allHit) {
        enemyBoard.sunkShipIndices.add(hitShipIdx);
        for (final c in hitShip.cells) {
          enemyBoard.marks[c.row][c.col] = CellMark.sunk;
        }
        // Автоматический ореол вокруг потопленного корабля
        for (final c in hitShip.cells) {
          for (var dr = -1; dr <= 1; dr++) {
            for (var dc = -1; dc <= 1; dc++) {
              final nr = c.row + dr;
              final nc = c.col + dc;
              if (nr >= 0 && nr < 10 && nc >= 0 && nc < 10) {
                if (enemyBoard.marks[nr][nc] == CellMark.unknown) {
                  enemyBoard.marks[nr][nc] = CellMark.halo;
                }
              }
            }
          }
        }

        if (enemyBoard.sunkShipIndices.length == enemyBoard.ships.length) {
          _phase = BattleshipPhase.finished;
          _winner = actor;
        }
      }
      return const ActionResult.ok();
    }

    return const ActionResult.rejected('Неизвестное действие.');
  }

  int _findShipIndexAt(List<ShipPlacement> ships, GridCell cell) {
    for (var i = 0; i < ships.length; i++) {
      if (ships[i].cells.contains(cell)) {
        return i;
      }
    }
    return -1;
  }

  String _russianStatusText(PlayerRole viewer) {
    switch (_phase) {
      case BattleshipPhase.setup:
        final myReady = _boardOf(viewer).ready;
        final enemyReady = _boardOf(viewer.opposite).ready;
        if (!myReady) {
          return 'Расставьте флот и нажмите «Готов к бою»';
        }
        if (!enemyReady) {
          return 'Флот готов. Ожидание расстановки соперника...';
        }
        return 'Начинаем бой!';
      case BattleshipPhase.battle:
        return viewer == _turn
            ? 'Ваш выстрел! Нажмите на клетку поля соперника'
            : 'Ход соперника...';
      case BattleshipPhase.finished:
        if (_winner == null) {
          return 'Партия завершена ничьей';
        }
        if (_endedByResign) {
          return _winner == viewer
              ? 'Вы победили (соперник сдался)!'
              : 'Вы сдались';
        }
        return _winner == viewer
            ? 'Победа! Весь флот соперника потоплен!'
            : 'Поражение — ваш флот потоплен';
    }
  }

  @override
  Map<String, dynamic> serializeForRole(PlayerRole viewer) {
    final myBoard = _boardOf(viewer);
    final enemyBoard = _boardOf(viewer.opposite);

    // Строго приватная фильтрация: передаём ТОЛЬКО потопленные корабли соперника.
    final enemySunkShips = <Map<String, dynamic>>[];
    final remainingCounts = <String, int>{'4': 0, '3': 0, '2': 0, '1': 0};
    for (var i = 0; i < enemyBoard.ships.length; i++) {
      final s = enemyBoard.ships[i];
      if (enemyBoard.sunkShipIndices.contains(i)) {
        enemySunkShips.add(s.toJson());
      } else {
        final key = '${s.length}';
        remainingCounts[key] = (remainingCounts[key] ?? 0) + 1;
      }
    }

    return <String, dynamic>{
      'phase': _phase.wireName,
      'myReady': myBoard.ready,
      'enemyReady': enemyBoard.ready,
      'isMyTurn': _phase == BattleshipPhase.battle && _turn == viewer,
      'isGameOver': isGameOver,
      'didIWin': _winner == viewer,
      'statusText': _russianStatusText(viewer),
      'myShips': myBoard.ships.map((s) => s.toJson()).toList(growable: false),
      'myGrid': myBoard.marks
          .map((row) => row.map((m) => m.wireName).toList(growable: false))
          .toList(growable: false),
      'enemyGrid': enemyBoard.marks
          .map((row) => row.map((m) => m.wireName).toList(growable: false))
          .toList(growable: false),
      'enemySunkShips': enemySunkShips,
      'enemyRemainingCounts': remainingCounts,
      'lastShot': _lastShot != null
          ? <String, int>{'row': _lastShot!.row, 'col': _lastShot!.col}
          : null,
    };
  }
}
