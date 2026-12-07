import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'battleship_engine.dart';
import 'battleship_models.dart';
import 'battleship_painters.dart';

/// Адаптивный экран «Морского боя» (расстановка флота + бой 10×10).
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
  bool _showEnemyTabOnNarrow = true;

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
    // Если нажали на уже стоящий корабль — убираем его для перестановки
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
            'Нельзя поставить корабль здесь (выход за край или касание).',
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
            constraints.maxWidth >= 640;

        final maxGrid = isWide
            ? math.min(constraints.maxHeight - 24, constraints.maxWidth - 310)
            : math.min(constraints.maxWidth - 16, constraints.maxHeight - 220);
        final gridSide = math.max(200.0, maxGrid);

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
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: widget.eInkMode ? AppTheme.eInkBackground : Colors.white,
            borderRadius: BorderRadius.circular(8),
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
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (!myReady) ...<Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <int>[4, 3, 2, 1].map((len) {
                    final left = rem[len] ?? 0;
                    final selected = _selectedShipLength == len;
                    return ChoiceChip(
                      label: Text('$len-пал. ($left)'),
                      selected: selected,
                      onSelected: left > 0
                          ? (_) => setState(() => _selectedShipLength = len)
                          : null,
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: () =>
                          setState(() => _horizontal = !_horizontal),
                      icon: const Icon(Icons.rotate_right),
                      label: Text(
                        _horizontal ? 'Повернуть (Гориз.)' : 'Повернуть (Верт.)',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _autoPlace,
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('Авторасстановка'),
                    ),
                    OutlinedButton(
                      onPressed: _clearDraft,
                      child: const Text('Очистить'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: allPlaced ? _submitFleet : null,
                  child: const Text('Готов к бою'),
                ),
              ] else
                const Text(
                  'Корабли расставлены. Нажмите на экран, когда соперник тоже будет готов.',
                ),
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
                  width: 280,
                  child: SingleChildScrollView(child: controls),
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: <Widget>[
              controls,
              const SizedBox(height: 8),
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

    final remaining = widget.snapshot['enemyRemainingCounts'] as Map<String, dynamic>? ??
        const <String, dynamic>{};

    return LayoutBuilder(
      builder: (context, constraints) {
        final showBothSideBySide =
            constraints.maxWidth >= 600 && constraints.maxWidth >= constraints.maxHeight;

        final statusBar = Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: widget.eInkMode ? AppTheme.eInkBackground : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.eInkMode
                  ? AppTheme.eInkForeground
                  : AppTheme.standardBorder,
              width: widget.eInkMode ? 2 : 1,
            ),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: <Widget>[
              Text(
                statusText,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Осталось у соперника: 4×${remaining['4'] ?? 0}  3×${remaining['3'] ?? 0}  2×${remaining['2'] ?? 0}  1×${remaining['1'] ?? 0}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        );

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

        if (showBothSideBySide) {
          final maxSide = math.min(
            (constraints.maxWidth - 40) / 2,
            constraints.maxHeight - 108,
          );
          final boardSide = math.max(180.0, maxSide);

          return Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: <Widget>[
                statusBar,
                const SizedBox(height: 8),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: <Widget>[
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Text(
                            'Поле соперника',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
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
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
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

        final boardSide = math.max(
          180.0,
          math.min(constraints.maxWidth - 16, constraints.maxHeight - 148),
        );

        return Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: <Widget>[
              statusBar,
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _TabButton(
                      label: 'Поле соперника',
                      selected: _showEnemyTabOnNarrow,
                      eInkMode: widget.eInkMode,
                      onTap: () => setState(() => _showEnemyTabOnNarrow = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TabButton(
                      label: 'Моё поле',
                      selected: !_showEnemyTabOnNarrow,
                      eInkMode: widget.eInkMode,
                      onTap: () => setState(() => _showEnemyTabOnNarrow = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Center(
                  child: _InteractiveBattleshipBoard(
                    side: boardSide,
                    marks: _showEnemyTabOnNarrow ? enemyGrid : myGrid,
                    ships: _showEnemyTabOnNarrow ? enemySunkShips : myShips,
                    eInkMode: widget.eInkMode,
                    lastShot: lastShot,
                    onCellTap: (_showEnemyTabOnNarrow && isMyTurn && !isGameOver)
                        ? fireAt
                        : null,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.selected,
    required this.eInkMode,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool eInkMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? (eInkMode
                  ? AppTheme.eInkForeground
                  : Theme.of(context).colorScheme.primary)
              : (eInkMode ? AppTheme.eInkBackground : Colors.white),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: eInkMode ? AppTheme.eInkForeground : AppTheme.standardBorder,
            width: eInkMode ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : Colors.black,
          ),
        ),
      ),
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
            color: eInkMode ? Colors.black : const Color(0xFF455A64),
            width: 2,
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
