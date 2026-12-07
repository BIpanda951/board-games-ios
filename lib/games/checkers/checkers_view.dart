import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'checkers_models.dart';
import 'checkers_painters.dart';

/// Адаптивный экран русских шашек с серийным взятием и автоориентацией.
class CheckersView extends StatefulWidget {
  const CheckersView({
    super.key,
    required this.snapshot,
    required this.eInkMode,
    required this.onAction,
  });

  final Map<String, dynamic> snapshot;
  final bool eInkMode;
  final void Function(Map<String, dynamic> action) onAction;

  @override
  State<CheckersView> createState() => _CheckersViewState();
}

class _CheckersViewState extends State<CheckersView> {
  CheckerPos? _selected;

  @override
  void didUpdateWidget(covariant CheckersView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot != widget.snapshot) {
      final chain = widget.snapshot['activeChainPos'] as Map<String, dynamic>?;
      if (chain != null) {
        _selected = CheckerPos(chain['row'] as int, chain['col'] as int);
      } else {
        _selected = null;
      }
    }
  }

  List<List<CheckerPiece?>> _parseBoard() {
    final raw = widget.snapshot['board'] as List<dynamic>;
    return raw.map((row) {
      return (row as List<dynamic>)
          .map(
            (cell) => cell == null
                ? null
                : CheckerPiece.fromJson(cell as Map<String, dynamic>),
          )
          .toList(growable: false);
    }).toList(growable: false);
  }

  Map<String, List<CheckerPos>> _parseLegalSteps() {
    final raw = widget.snapshot['legalSteps'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    return raw.map((key, value) {
      final targets = (value as List<dynamic>).map((item) {
        final m = item as Map<String, dynamic>;
        return CheckerPos(m['toRow'] as int, m['toCol'] as int);
      }).toList(growable: false);
      return MapEntry(key, targets);
    });
  }

  void _onSquareTap(
    CheckerPos pos,
    List<List<CheckerPiece?>> board,
    CheckerColor myColor,
    CheckerColor turn,
    bool isGameOver,
    CheckerPos? activeChainPos,
    Map<String, List<CheckerPos>> legalSteps,
  ) {
    if (isGameOver || myColor != turn) {
      return;
    }

    final effectiveSelected = activeChainPos ?? _selected;
    if (effectiveSelected != null) {
      final targets = legalSteps[effectiveSelected.key] ?? const <CheckerPos>[];
      if (targets.contains(pos)) {
        widget.onAction(<String, dynamic>{
          'kind': 'step',
          'fromRow': effectiveSelected.row,
          'fromCol': effectiveSelected.col,
          'toRow': pos.row,
          'toCol': pos.col,
        });
        if (activeChainPos == null) {
          setState(() => _selected = null);
        }
        return;
      }
      if (activeChainPos != null) {
        return; // В серии взятий нельзя переключаться на другую шашку
      }
      if (effectiveSelected == pos) {
        setState(() => _selected = null);
        return;
      }
    }

    final tapped = board[pos.row][pos.col];
    if (tapped != null &&
        tapped.color == myColor &&
        (legalSteps[pos.key]?.isNotEmpty ?? false)) {
      setState(() => _selected = pos);
    } else {
      setState(() => _selected = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = _parseBoard();
    final myColor = CheckerColor.fromWire(widget.snapshot['myColor'] as String?);
    final turn = CheckerColor.fromWire(widget.snapshot['turn'] as String?);
    final statusText = (widget.snapshot['statusText'] as String?) ?? '';
    final isGameOver = widget.snapshot['isGameOver'] == true;
    final mustCapture = widget.snapshot['mustCapture'] == true;
    final flipped = myColor == CheckerColor.black;

    final chainMap = widget.snapshot['activeChainPos'] as Map<String, dynamic>?;
    final activeChainPos = chainMap != null
        ? CheckerPos(chainMap['row'] as int, chainMap['col'] as int)
        : null;
    final selected = activeChainPos ?? _selected;

    final capturedInChain = (widget.snapshot['capturedInChain'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => CheckerPos(e['row'] as int, e['col'] as int))
        .toSet();

    final lastFromMap = widget.snapshot['lastFrom'] as Map<String, dynamic>?;
    final lastToMap = widget.snapshot['lastTo'] as Map<String, dynamic>?;
    final lastFrom = lastFromMap != null
        ? CheckerPos(lastFromMap['row'] as int, lastFromMap['col'] as int)
        : null;
    final lastTo = lastToMap != null
        ? CheckerPos(lastToMap['row'] as int, lastToMap['col'] as int)
        : null;

    final legalSteps = _parseLegalSteps();
    final legalTargets = (selected != null && myColor == turn && !isGameOver)
        ? (legalSteps[selected.key]?.toSet() ?? const <CheckerPos>{})
        : const <CheckerPos>{};

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > constraints.maxHeight * 1.15 &&
            constraints.maxWidth >= 600;

        final infoPanel = Container(
          padding: const EdgeInsets.all(10),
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
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Вы играете за: ${myColor.russianTitle}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (mustCapture && myColor == turn && !isGameOver) ...<Widget>[
                const SizedBox(height: 6),
                const Text(
                  'Обязательное взятие!',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ],
            ],
          ),
        );

        final maxBoardSide = isWide
            ? math.min(constraints.maxHeight - 16, constraints.maxWidth - 260)
            : math.min(constraints.maxWidth - 16, constraints.maxHeight - 116);
        final boardSide = math.max(200.0, maxBoardSide);

        final boardWidget = Center(
          child: Container(
            width: boardSide,
            height: boardSide,
            decoration: BoxDecoration(
              border: Border.all(
                color: widget.eInkMode
                    ? AppTheme.eInkForeground
                    : const Color(0xFF4E342E),
                width: 2,
              ),
            ),
            child: Stack(
              children: <Widget>[
                CustomPaint(
                  size: Size.square(boardSide),
                  painter: CheckersBoardPainter(
                    eInkMode: widget.eInkMode,
                    flipped: flipped,
                    selectedSquare: selected,
                    lastFrom: lastFrom,
                    lastTo: lastTo,
                    legalTargets: legalTargets,
                  ),
                ),
                GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8,
                  ),
                  itemCount: 64,
                  itemBuilder: (context, index) {
                    final vr = index ~/ 8;
                    final vc = index % 8;
                    final r = flipped ? 7 - vr : vr;
                    final c = flipped ? 7 - vc : vc;
                    final pos = CheckerPos(r, c);
                    final piece = board[r][c];
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _onSquareTap(
                        pos,
                        board,
                        myColor,
                        turn,
                        isGameOver,
                        activeChainPos,
                        legalSteps,
                      ),
                      child: piece == null
                          ? const SizedBox.expand()
                          : Padding(
                              padding: const EdgeInsets.all(2),
                              child: CustomPaint(
                                painter: CheckerPiecePainter(
                                  piece: piece,
                                  eInkMode: widget.eInkMode,
                                  isCapturedInChain:
                                      capturedInChain.contains(pos),
                                ),
                              ),
                            ),
                    );
                  },
                ),
              ],
            ),
          ),
        );

        if (isWide) {
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: <Widget>[
                Expanded(child: boardWidget),
                const SizedBox(width: 12),
                SizedBox(width: 240, child: infoPanel),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: <Widget>[
              infoPanel,
              const SizedBox(height: 8),
              Expanded(child: boardWidget),
            ],
          ),
        );
      },
    );
  }
}
