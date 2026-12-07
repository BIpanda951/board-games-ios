import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/widgets/board_hud_bar.dart';
import 'checkers_models.dart';
import 'checkers_painters.dart';

/// Виджет русских шашек строго по компоновке Lidraughts / Lichess.
class CheckersView extends StatefulWidget {
  const CheckersView({
    super.key,
    required this.snapshot,
    required this.eInkMode,
    required this.onAction,
    this.myName = 'Вы',
    this.opponentName = 'Соперник',
    this.onResign,
    this.onOfferDraw,
    this.onOpenMenu,
  });

  final Map<String, dynamic> snapshot;
  final bool eInkMode;
  final void Function(Map<String, dynamic> action) onAction;
  final String myName;
  final String opponentName;
  final VoidCallback? onResign;
  final VoidCallback? onOfferDraw;
  final VoidCallback? onOpenMenu;

  @override
  State<CheckersView> createState() => _CheckersViewState();
}

class _CheckersViewState extends State<CheckersView> {
  CheckerPos? _selected;
  bool _manualFlip = false;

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
        return;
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

    final baseFlipped = myColor == CheckerColor.black;
    final flipped = _manualFlip ? !baseFlipped : baseFlipped;

    final chainMap = widget.snapshot['activeChainPos'] as Map<String, dynamic>?;
    final activeChainPos = chainMap != null
        ? CheckerPos(chainMap['row'] as int, chainMap['col'] as int)
        : null;
    final selected = activeChainPos ?? _selected;

    final capturedInChain =
        (widget.snapshot['capturedInChain'] as List<dynamic>? ??
                const <dynamic>[])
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

    var whiteCount = 0;
    var blackCount = 0;
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final p = board[r][c];
        if (p != null) {
          if (p.color == CheckerColor.white) {
            whiteCount += 1;
          } else {
            blackCount += 1;
          }
        }
      }
    }

    final oppColor = myColor.opposite;
    final myCount = myColor == CheckerColor.white ? whiteCount : blackCount;
    final oppCount = oppColor == CheckerColor.white ? whiteCount : blackCount;

    final myBadge = isGameOver
        ? statusText
        : (mustCapture && turn == myColor ? 'БОЙ' : null);

    return LayoutBuilder(
      builder: (context, constraints) {
        const hudReserve = 148.0;
        final boardSide = math.max(
          180.0,
          math.min(constraints.maxWidth - 8, constraints.maxHeight - hudReserve),
        );

        return Center(
          child: SizedBox(
            width: math.max(boardSide, math.min(constraints.maxWidth - 8, 560)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  BoardPlayerStrip(
                    name: '${widget.opponentName} (${oppColor.russianTitle})',
                    isTurn: !isGameOver && turn == oppColor,
                    eInkMode: widget.eInkMode,
                    trailing: Text(
                      '$oppCount шт.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: boardSide,
                    height: boardSide,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: widget.eInkMode
                            ? Colors.black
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
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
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
                  const SizedBox(height: 4),
                  BoardPlayerStrip(
                    name: '${widget.myName} (${myColor.russianTitle})',
                    isTurn: !isGameOver && turn == myColor,
                    eInkMode: widget.eInkMode,
                    statusBadge: myBadge,
                    trailing: Text(
                      '$myCount шт.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  BoardActionIconBar(
                    eInkMode: widget.eInkMode,
                    isGameOver: isGameOver,
                    supportsDrawOffer: true,
                    onResign: widget.onResign,
                    onOfferDraw: widget.onOfferDraw,
                    onFlipBoard: () =>
                        setState(() => _manualFlip = !_manualFlip),
                    onOpenMenu: widget.onOpenMenu,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
