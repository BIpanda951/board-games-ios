import '../../core/models/game_type.dart';
import '../../core/models/player_role.dart';
import '../game_engine.dart';
import 'checkers_models.dart';

class CheckersStep {
  const CheckersStep({
    required this.from,
    required this.to,
    this.captured,
  });

  final CheckerPos from;
  final CheckerPos to;
  final CheckerPos? captured;

  bool get isCapture => captured != null;
}

/// Полный авторитетный движок русских шашек (8×8).
class CheckersEngine implements GameEngine {
  CheckersEngine() {
    reset();
  }

  late List<List<CheckerPiece?>> _board;
  CheckerColor _turn = CheckerColor.white;
  CheckerColor _hostColor = CheckerColor.white;
  CheckersStatus _status = CheckersStatus.playing;

  /// Активная шашка в незавершённой серии взятий (серийный бой).
  CheckerPos? _activeChainPos;
  final Set<CheckerPos> _capturedInChain = <CheckerPos>{};
  CheckerPos? _lastFrom;
  CheckerPos? _lastTo;

  @override
  GameType get gameType => GameType.checkers;

  @override
  bool get isGameOver => _status.isGameOver;

  CheckerColor get turn => _turn;
  CheckerColor get hostColor => _hostColor;
  CheckersStatus get status => _status;
  CheckerPos? get activeChainPos => _activeChainPos;

  CheckerPiece? pieceAt(int row, int col) => _board[row][col];

  CheckerColor colorForRole(PlayerRole role) {
    return role == PlayerRole.host ? _hostColor : _hostColor.opposite;
  }

  @override
  void reset({bool swapSides = false}) {
    _hostColor = swapSides ? _hostColor.opposite : CheckerColor.white;
    _board = List<List<CheckerPiece?>>.generate(
      8,
      (_) => List<CheckerPiece?>.filled(8, null),
    );
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 8; c++) {
        if ((r + c) % 2 == 1) {
          _board[r][c] = const CheckerPiece(CheckerColor.black);
        }
      }
    }
    for (var r = 5; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        if ((r + c) % 2 == 1) {
          _board[r][c] = const CheckerPiece(CheckerColor.white);
        }
      }
    }
    _turn = CheckerColor.white;
    _status = CheckersStatus.playing;
    _activeChainPos = null;
    _capturedInChain.clear();
    _lastFrom = null;
    _lastTo = null;
  }

  /// Настройка произвольной позиции для unit-тестов.
  void setupCustomPosition({
    required List<List<CheckerPiece?>> board,
    required CheckerColor turn,
  }) {
    _board = List<List<CheckerPiece?>>.generate(
      8,
      (r) => List<CheckerPiece?>.from(board[r]),
    );
    _turn = turn;
    _status = CheckersStatus.playing;
    _activeChainPos = null;
    _capturedInChain.clear();
    _lastFrom = null;
    _lastTo = null;
    _checkWinCondition();
  }

  @override
  void applyDrawAgreement() {
    if (!isGameOver) {
      _status = CheckersStatus.drawAgreement;
    }
  }

  @override
  void applyResign(PlayerRole actor) {
    if (isGameOver) {
      return;
    }
    final c = colorForRole(actor);
    _status = c == CheckerColor.white
        ? CheckersStatus.blackWinsResign
        : CheckersStatus.whiteWinsResign;
  }

  @override
  ActionResult applyAction(PlayerRole actor, Map<String, dynamic> action) {
    if (isGameOver) {
      return const ActionResult.rejected('Партия уже завершена.');
    }
    if (colorForRole(actor) != _turn) {
      return const ActionResult.rejected('Сейчас ход соперника.');
    }
    if (action['kind'] != 'step') {
      return const ActionResult.rejected('Неизвестное действие.');
    }

    final fromRow = action['fromRow'];
    final fromCol = action['fromCol'];
    final toRow = action['toRow'];
    final toCol = action['toCol'];
    if (fromRow is! int || fromCol is! int || toRow is! int || toCol is! int) {
      return const ActionResult.rejected('Некорректные координаты хода.');
    }

    final from = CheckerPos(fromRow, fromCol);
    final to = CheckerPos(toRow, toCol);
    if (!from.isValid || !to.isValid || !to.isDark) {
      return const ActionResult.rejected('Недопустимая клетка.');
    }

    final legalSteps = getLegalStepsForTurn();
    final matched = legalSteps.where((s) => s.from == from && s.to == to);
    if (matched.isEmpty) {
      final hasCaptures = legalSteps.any((s) => s.isCapture);
      if (hasCaptures) {
        return const ActionResult.rejected('Взятие обязательно!');
      }
      return const ActionResult.rejected('Недопустимый ход.');
    }

    _executeStep(matched.first);
    return const ActionResult.ok();
  }

  void _executeStep(CheckersStep step) {
    var moving = _board[step.from.row][step.from.col]!;
    _board[step.from.row][step.from.col] = null;

    // Превращение в дамку (в том числе в процессе боя по русским правилам)
    final reachedBackRank =
        (moving.color == CheckerColor.white && step.to.row == 0) ||
            (moving.color == CheckerColor.black && step.to.row == 7);
    if (!moving.isKing && reachedBackRank) {
      moving = moving.copyWith(isKing: true);
    }

    _board[step.to.row][step.to.col] = moving;
    _lastFrom = step.from;
    _lastTo = step.to;

    if (step.captured != null) {
      _capturedInChain.add(step.captured!);
      final followUps = _captureStepsFrom(
        _board,
        step.to,
        moving,
        _capturedInChain,
      );
      if (followUps.isNotEmpty) {
        _activeChainPos = step.to;
        return;
      }
      // Серия взятий завершена: снимаем все срубленные шашки с доски
      for (final cap in _capturedInChain) {
        _board[cap.row][cap.col] = null;
      }
      _capturedInChain.clear();
      _activeChainPos = null;
    } else {
      _activeChainPos = null;
      _capturedInChain.clear();
    }

    _turn = _turn.opposite;
    _checkWinCondition();
  }

  List<CheckersStep> getLegalStepsForTurn() {
    if (isGameOver) {
      return const <CheckersStep>[];
    }

    if (_activeChainPos != null) {
      final piece = _board[_activeChainPos!.row][_activeChainPos!.col];
      if (piece == null) {
        return const <CheckersStep>[];
      }
      return _captureStepsFrom(
        _board,
        _activeChainPos!,
        piece,
        _capturedInChain,
      );
    }

    final captures = <CheckersStep>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final p = _board[r][c];
        if (p == null || p.color != _turn) {
          continue;
        }
        captures.addAll(
          _captureStepsFrom(_board, CheckerPos(r, c), p, const <CheckerPos>{}),
        );
      }
    }
    if (captures.isNotEmpty) {
      return captures;
    }

    final quiet = <CheckersStep>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final p = _board[r][c];
        if (p == null || p.color != _turn) {
          continue;
        }
        quiet.addAll(_quietStepsFrom(_board, CheckerPos(r, c), p));
      }
    }
    return quiet;
  }

  List<CheckersStep> _quietStepsFrom(
    List<List<CheckerPiece?>> board,
    CheckerPos from,
    CheckerPiece piece,
  ) {
    final steps = <CheckersStep>[];
    if (!piece.isKing) {
      final dir = piece.color == CheckerColor.white ? -1 : 1;
      for (final dc in const <int>[-1, 1]) {
        final nr = from.row + dir;
        final nc = from.col + dc;
        if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8 && board[nr][nc] == null) {
          steps.add(CheckersStep(from: from, to: CheckerPos(nr, nc)));
        }
      }
    } else {
      const dirs = <(int, int)>[(-1, -1), (-1, 1), (1, -1), (1, 1)];
      for (final (dr, dc) in dirs) {
        var nr = from.row + dr;
        var nc = from.col + dc;
        while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
          if (board[nr][nc] != null) {
            break;
          }
          steps.add(CheckersStep(from: from, to: CheckerPos(nr, nc)));
          nr += dr;
          nc += dc;
        }
      }
    }
    return steps;
  }

  List<CheckersStep> _captureStepsFrom(
    List<List<CheckerPiece?>> board,
    CheckerPos from,
    CheckerPiece piece,
    Set<CheckerPos> alreadyCaptured,
  ) {
    final steps = <CheckersStep>[];
    const dirs = <(int, int)>[(-1, -1), (-1, 1), (1, -1), (1, 1)];

    if (!piece.isKing) {
      for (final (dr, dc) in dirs) {
        final mid = CheckerPos(from.row + dr, from.col + dc);
        final land = CheckerPos(from.row + dr * 2, from.col + dc * 2);
        if (!mid.isValid || !land.isValid) {
          continue;
        }
        final midPiece = board[mid.row][mid.col];
        if (midPiece == null ||
            midPiece.color == piece.color ||
            alreadyCaptured.contains(mid)) {
          continue;
        }
        if (board[land.row][land.col] == null) {
          steps.add(CheckersStep(from: from, to: land, captured: mid));
        }
      }
      return steps;
    }

    // Дальнобойная дамка
    for (final (dr, dc) in dirs) {
      var nr = from.row + dr;
      var nc = from.col + dc;
      CheckerPos? enemyPos;
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = board[nr][nc];
        if (p != null) {
          final pos = CheckerPos(nr, nc);
          if (p.color == piece.color || alreadyCaptured.contains(pos)) {
            break;
          }
          enemyPos = pos;
          break;
        }
        nr += dr;
        nc += dc;
      }
      if (enemyPos == null) {
        continue;
      }

      // Все пустые клетки за сбитой шашкой по этому лучу
      final rayLandings = <CheckerPos>[];
      nr = enemyPos.row + dr;
      nc = enemyPos.col + dc;
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        if (board[nr][nc] != null) {
          break;
        }
        rayLandings.add(CheckerPos(nr, nc));
        nr += dr;
        nc += dc;
      }
      if (rayLandings.isEmpty) {
        continue;
      }

      // Если хотя бы с одной клетки приземления можно продолжить бой —
      // по русским правилам разрешены только клетки с продолжением взятия.
      final continuingLandings = <CheckerPos>[];
      final nextCaptured = <CheckerPos>{...alreadyCaptured, enemyPos};

      for (final land in rayLandings) {
        final simBoard = List<List<CheckerPiece?>>.generate(
          8,
          (r) => List<CheckerPiece?>.from(board[r]),
        );
        simBoard[from.row][from.col] = null;
        simBoard[land.row][land.col] = piece;
        final next = _captureStepsFrom(simBoard, land, piece, nextCaptured);
        if (next.isNotEmpty) {
          continuingLandings.add(land);
        }
      }

      final validLandings =
          continuingLandings.isNotEmpty ? continuingLandings : rayLandings;
      for (final land in validLandings) {
        steps.add(CheckersStep(from: from, to: land, captured: enemyPos));
      }
    }

    return steps;
  }

  void _checkWinCondition() {
    var whiteCount = 0;
    var blackCount = 0;
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final p = _board[r][c];
        if (p != null) {
          if (p.color == CheckerColor.white) {
            whiteCount += 1;
          } else {
            blackCount += 1;
          }
        }
      }
    }
    if (whiteCount == 0) {
      _status = CheckersStatus.blackWins;
      return;
    }
    if (blackCount == 0) {
      _status = CheckersStatus.whiteWins;
      return;
    }
    if (getLegalStepsForTurn().isEmpty) {
      _status = _turn == CheckerColor.white
          ? CheckersStatus.blackWins
          : CheckersStatus.whiteWins;
    }
  }

  String russianStatusText(CheckerColor viewerColor) {
    switch (_status) {
      case CheckersStatus.playing:
        final myTurn = viewerColor == _turn;
        final chainText =
            _activeChainPos != null ? ' • Продолжите серию взятий!' : '';
        final base = myTurn
            ? 'Ваш ход (${_turn.russianTitle})'
            : 'Ход соперника (${_turn.russianTitle})';
        return base + chainText;
      case CheckersStatus.whiteWins:
        return 'Победа белых!';
      case CheckersStatus.blackWins:
        return 'Победа чёрных!';
      case CheckersStatus.whiteWinsResign:
        return 'Победа белых (соперник сдался)';
      case CheckersStatus.blackWinsResign:
        return 'Победа чёрных (соперник сдался)';
      case CheckersStatus.drawAgreement:
        return 'Ничья по соглашению';
    }
  }

  @override
  Map<String, dynamic> serializeForRole(PlayerRole viewer) {
    final viewerColor = colorForRole(viewer);
    final steps = getLegalStepsForTurn();
    final legalByOrigin = <String, List<Map<String, int>>>{};
    var mustCapture = false;
    for (final s in steps) {
      if (s.isCapture) {
        mustCapture = true;
      }
      legalByOrigin.putIfAbsent(s.from.key, () => <Map<String, int>>[]);
      legalByOrigin[s.from.key]!.add(<String, int>{
        'toRow': s.to.row,
        'toCol': s.to.col,
      });
    }

    return <String, dynamic>{
      'board': _board
          .map(
            (row) => row.map((p) => p?.toJson()).toList(growable: false),
          )
          .toList(growable: false),
      'turn': _turn.wireName,
      'myColor': viewerColor.wireName,
      'status': _status.wireName,
      'statusText': russianStatusText(viewerColor),
      'isGameOver': isGameOver,
      'mustCapture': mustCapture,
      'activeChainPos': _activeChainPos != null
          ? <String, int>{
              'row': _activeChainPos!.row,
              'col': _activeChainPos!.col,
            }
          : null,
      'capturedInChain': _capturedInChain
          .map((p) => <String, int>{'row': p.row, 'col': p.col})
          .toList(growable: false),
      'lastFrom': _lastFrom != null
          ? <String, int>{'row': _lastFrom!.row, 'col': _lastFrom!.col}
          : null,
      'lastTo': _lastTo != null
          ? <String, int>{'row': _lastTo!.row, 'col': _lastTo!.col}
          : null,
      'legalSteps': legalByOrigin,
    };
  }
}
