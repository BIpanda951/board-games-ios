import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'battleship_engine.dart';
import 'battleship_models.dart';
import 'battleship_painters.dart';

/// Обычный классический Морской бой без наворотов:
/// два плоских поля 10×10 (в портрете друг над другом с приоритетом на поле стрельбы).
class BattleshipView extends StatefulWidget {
  const BattleshipView({
    super.key,
    required this.snapshot,
    required this.eInkMode,
    required this.onAction,
  });

  final Map<String, dynamic> snapshot;
  final bool eInkMode;
  final void Function(Map<String, dynamic> action) onAction;

  @override
  State<BattleshipView> createState() => _BattleshipViewState();
}

class _BattleshipViewState extends State<BattleshipView> {
  final List<ShipPlacement> _draftShips = <ShipPlacement>[];
  int _selectedShipLength = 4;
  bool _horizontal = true;

  @override
  void didUpdateWidget(covariant BattleshipView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldPhase = oldWidget.snapshot['phase'];
    final newPhase = widget.snapshot['phase'];
    if (oldPhase != newPhase && newPhase == BattleshipPhase.setup.wireName) {
      _draftShips.clear();
      _selectedShipLength = 4;
      _horizontal = true;
    }
  }

  List<List<CellMark>> _parseMarks(String key) {
    final raw = widget.snapshot[key] as List<dynamic>;
    return raw.map((row) {
      return (row as List<dynamic>)
          .map((m) => CellMark.fromWire(m as String?))
          .toList(growable: false);
    }).toList(growable: false);
  }

  List<ShipPlacement> _parseShips(String key) {
    final raw = widget.snapshot[key] as List<dynamic>? ?? const <dynamic>[];
    return raw
        .map((e) => ShipPlacement.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Map<int, int> _remainingDraftCounts() {
    final expected = <int, int>{4: 1, 3: 2, 2: 3, 1: 4};
    for (final s in _draftShips) {
      expected[s.length] = (expected[s.length] ?? 0) - 1;
    }
    return expected;
  }

  void _pickNextAvailableLength() {
    final rem = _remainingDraftCounts();
    for (final len in const <int>[4, 3, 2, 1]) {
      if ((rem[len] ?? 0) > 0) {
        _selectedShipLength = len;
        return;
      }
    }
  }

  void _onSetupCellTap(int row, int col) {
    if (widget.snapshot['myReady'] == true) {
      return;
    }
    final cell = GridCell(row, col);
    final existingIdx = _draftShips.indexWhere((s) => s.cells.contains(cell));
    if (existingIdx != -1) {
      setState(() {
        final removed = _draftShips.removeAt(existingIdx);
        _selectedShipLength = removed.length;
      });
      return;
    }

    final rem = _remainingDraftCounts();
    if ((rem[_selectedShipLength] ?? 0) <= 0) {
      _pickNextAvailableLength();
      if ((_remainingDraftCounts()[_selectedShipLength] ?? 0) <= 0) {
        return;
      }
    }

    final candidate = ShipPlacement(
      row: row,
      col: col,
      length: _selectedShipLength,
      horizontal: _horizontal,
    );
    if (!BattleshipEngine.canPlaceShip(_draftShips, candidate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Корабли не могут касаться друг друга или выходить за поле.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _draftShips.add(candidate);
      _pickNextAvailableLength();
    });
  }

  void _autoPlace() {
    setState(() {
      _draftShips
        ..clear()
        ..addAll(BattleshipEngine.autoPlaceFleet());
    });
  }

  void _clearDraft() {
    setState(() {
      _draftShips.clear();
      _selectedShipLength = 4;
    });
  }

  void _submitFleet() {
    widget.onAction(<String, dynamic>{
      'kind': 'place_fleet',
      'ships': _draftShips.map((s) => s.toJson()).toList(growable: false),
    });
  }

  @override
  Widget build(BuildContext context) {
    final phase = BattleshipPhase.fromWire(widget.snapshot['phase'] as String?);
    final statusText = (widget.snapshot['statusText'] as String?) ?? '';

    if (phase == BattleshipPhase.setup) {
      return _buildSetupPhase(statusText);
    }
    return _buildBattlePhase(statusText);
  }

  Widget _buildSetupPhase(String statusText) {
    final myReady = widget.snapshot['myReady'] == true;
    final displayedShips =
        myReady ? _parseShips('myShips') : List<ShipPlacement>.from(_draftShips);
    final emptyMarks = List<List<CellMark>>.generate(
      10,
      (_) => List<CellMark>.filled(10, CellMark.unknown),
    );
    final rem = _remainingDraftCounts();
    final allPlaced = _draftShips.length == 10;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > constraints.maxHeight * 1.15 &&
            constraints.maxWidth >= 600;

        final maxGrid = isWide
            ? math.min(constraints.maxHeight - 16, constraints.maxWidth - 280)
            : math.min(constraints.maxWidth - 12, constraints.maxHeight - 190);
        final gridSide = math.max(180.0, maxGrid);

        final gridWidget = Center(
          child: _InteractiveBattleshipBoard(
            side: gridSide,
            marks: emptyMarks,
            ships: displayedShips,
            eInkMode: widget.eInkMode,
            onCellTap: myReady ? null : _onSetupCellTap,
          ),
        );

        final controls = Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: widget.eInkMode ? AppTheme.eInkBackground : Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: widget.eInkMode
                  ? AppTheme.eInkForeground
                  : AppTheme.standardBorder,
              width: widget.eInkMode ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                statusText,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (!myReady) ...<Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <int>[4, 3, 2, 1].map((len) {
                    final left = rem[len] ?? 0;
                    final selected = _selectedShipLength == len;
                    return ChoiceChip(
                      label: Text('$len-п ($left)'),
                      selected: selected,
                      onSelected: left > 0
                          ? (_) => setState(() => _selectedShipLength = len)
                          : null,
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    OutlinedButton(
                      onPressed: _autoPlace,
                      child: const Text('Случайно'),
                    ),
                    OutlinedButton(
                      onPressed: () =>
                          setState(() => _horizontal = !_horizontal),
                      child: Text(_horizontal ? 'Гориз.' : 'Верт.'),
                    ),
                    OutlinedButton(
                      onPressed: _clearDraft,
                      child: const Text('Очистить'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: allPlaced ? _submitFleet : null,
                  child: const Text('Готов'),
                ),
              ] else
                const Text('Флот расставлен. Ожидание соперника...'),
            ],
          ),
        );

        if (isWide) {
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: <Widget>[
                Expanded(child: gridWidget),
                const SizedBox(width: 12),
                SizedBox(
                  width: 260,
                  child: SingleChildScrollView(child: controls),
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: <Widget>[
              controls,
              const SizedBox(height: 6),
              Expanded(child: gridWidget),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBattlePhase(String statusText) {
    final myGrid = _parseMarks('myGrid');
    final enemyGrid = _parseMarks('enemyGrid');
    final myShips = _parseShips('myShips');
    final enemySunkShips = _parseShips('enemySunkShips');
    final isMyTurn = widget.snapshot['isMyTurn'] == true;
    final isGameOver = widget.snapshot['isGameOver'] == true;
    final lastShotMap = widget.snapshot['lastShot'] as Map<String, dynamic>?;
    final lastShot = lastShotMap != null
        ? GridCell(lastShotMap['row'] as int, lastShotMap['col'] as int)
        : null;

    final remaining =
        widget.snapshot['enemyRemainingCounts'] as Map<String, dynamic>? ??
            const <String, dynamic>{};

    void fireAt(int r, int c) {
      if (!isMyTurn || isGameOver) {
        return;
      }
      widget.onAction(<String, dynamic>{
        'kind': 'fire',
        'row': r,
        'col': c,
      });
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscape =
            constraints.maxWidth >= constraints.maxHeight * 1.1 &&
                constraints.maxWidth >= 560;

        final headerBar = Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: widget.eInkMode ? AppTheme.eInkBackground : Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: widget.eInkMode
                  ? AppTheme.eInkForeground
                  : AppTheme.standardBorder,
              width: widget.eInkMode ? 2 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '4:${remaining['4'] ?? 0}  3:${remaining['3'] ?? 0}  2:${remaining['2'] ?? 0}  1:${remaining['1'] ?? 0}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );

        if (isLandscape) {
          final maxSide = math.min(
            (constraints.maxWidth - 36) / 2,
            constraints.maxHeight - 76,
          );
          final boardSide = math.max(160.0, maxSide);

          return Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: <Widget>[
                headerBar,
                const SizedBox(height: 6),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: <Widget>[
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Text(
                            'Поле противника',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          _InteractiveBattleshipBoard(
                            side: boardSide,
                            marks: enemyGrid,
                            ships: enemySunkShips,
                            eInkMode: widget.eInkMode,
                            lastShot: lastShot,
                            onCellTap: (isMyTurn && !isGameOver) ? fireAt : null,
                          ),
                        ],
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Text(
                            'Моё поле',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          _InteractiveBattleshipBoard(
                            side: boardSide,
                            marks: myGrid,
                            ships: myShips,
                            eInkMode: widget.eInkMode,
                            lastShot: lastShot,
                            onCellTap: null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Портретная ориентация: оба поля видны сразу, приоритет размера у «Поле противника»
        final availH = math.max(240.0, constraints.maxHeight - 92);
        final enemySide = math.max(
          140.0,
          math.min(constraints.maxWidth - 16, availH * 0.60),
        );
        final mySide = math.max(
          110.0,
          math.min(constraints.maxWidth - 16, availH - enemySide - 10),
        );

        return Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: <Widget>[
              headerBar,
              const SizedBox(height: 6),
              const Text(
                'Поле противника',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              _InteractiveBattleshipBoard(
                side: enemySide,
                marks: enemyGrid,
                ships: enemySunkShips,
                eInkMode: widget.eInkMode,
                lastShot: lastShot,
                onCellTap: (isMyTurn && !isGameOver) ? fireAt : null,
              ),
              const SizedBox(height: 6),
              const Text(
                'Моё поле',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              _InteractiveBattleshipBoard(
                side: mySide,
                marks: myGrid,
                ships: myShips,
                eInkMode: widget.eInkMode,
                lastShot: lastShot,
                onCellTap: null,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InteractiveBattleshipBoard extends StatelessWidget {
  const _InteractiveBattleshipBoard({
    required this.side,
    required this.marks,
    required this.ships,
    required this.eInkMode,
    required this.onCellTap,
    this.lastShot,
  });

  final double side;
  final List<List<CellMark>> marks;
  final List<ShipPlacement> ships;
  final bool eInkMode;
  final GridCell? lastShot;
  final void Function(int row, int col)? onCellTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: onCellTap == null
          ? null
          : (details) {
              final cellSize = side / 11.0;
              final col = ((details.localPosition.dx - cellSize) / cellSize)
                  .floor();
              final row = ((details.localPosition.dy - cellSize) / cellSize)
                  .floor();
              if (row >= 0 && row < 10 && col >= 0 && col < 10) {
                onCellTap!(row, col);
              }
            },
      child: Container(
        width: side,
        height: side,
        decoration: BoxDecoration(
          border: Border.all(
            color: eInkMode ? Colors.black : const Color(0xFF37474F),
            width: eInkMode ? 2 : 1.5,
          ),
        ),
        child: CustomPaint(
          size: Size.square(side),
          painter: BattleshipGridPainter(
            marks: marks,
            ships: ships,
            eInkMode: eInkMode,
            lastShot: lastShot,
          ),
        ),
      ),
    );
  }
}
