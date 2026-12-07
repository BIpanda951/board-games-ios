import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'chess_models.dart';
import 'chess_painters.dart';

/// Адаптивный виджет шахмат с автоориентацией и управлением нажатием (tap-to-select -> tap-to-move).
class ChessView extends StatefulWidget {
  const ChessView({
    super.key,
    required this.snapshot,
    required this.eInkMode,
    required this.onAction,
  });

  final Map<String, dynamic> snapshot;
  final bool eInkMode;
  final void Function(Map<String, dynamic> action) onAction;

  @override
  State<ChessView> createState() => _ChessViewState();
}

class _ChessViewState extends State<ChessView> {
  BoardPos? _selected;

  @override
  void didUpdateWidget(covariant ChessView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot != widget.snapshot) {
      _selected = null;
    }
  }

  List<List<ChessPiece?>> _parseBoard() {
    final raw = widget.snapshot['board'] as List<dynamic>;
    return raw.map((row) {
      final list = row as List<dynamic>;
      return list
          .map(
            (cell) => cell == null
                ? null
                : ChessPiece.fromJson(cell as Map<String, dynamic>),
          )
          .toList(growable: false);
    }).toList(growable: false);
  }

  Map<String, List<Map<String, dynamic>>> _parseLegalMoves() {
    final raw = widget.snapshot['legalMoves'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    return raw.map((key, value) {
      final list = (value as List<dynamic>)
          .map((e) => e as Map<String, dynamic>)
          .toList(growable: false);
      return MapEntry(key, list);
    });
  }

  Future<void> _handleSquareTap(
    BoardPos pos,
    List<List<ChessPiece?>> board,
    ChessColor myColor,
    ChessColor turn,
    bool isGameOver,
    Map<String, List<Map<String, dynamic>>> legalMoves,
  ) async {
    if (isGameOver || myColor != turn) {
      return;
    }

    final selected = _selected;
    if (selected != null) {
      if (selected == pos) {
        setState(() => _selected = null);
        return;
      }

      final originMoves = legalMoves[selected.key] ?? const <Map<String, dynamic>>[];
      final matching = originMoves
          .where((m) => m['toRow'] == pos.row && m['toCol'] == pos.col)
          .toList(growable: false);

      if (matching.isNotEmpty) {
        String? promotion;
        if (matching.any((m) => m['promotion'] != null)) {
          promotion = await _pickPromotionPiece(myColor);
          if (promotion == null || !mounted) {
            return;
          }
        }
        widget.onAction(<String, dynamic>{
          'kind': 'move',
          'fromRow': selected.row,
          'fromCol': selected.col,
          'toRow': pos.row,
          'toCol': pos.col,
          'promotion': ?promotion,
        });
        setState(() => _selected = null);
        return;
      }
    }

    final tappedPiece = board[pos.row][pos.col];
    if (tappedPiece != null &&
        tappedPiece.color == myColor &&
        (legalMoves[pos.key]?.isNotEmpty ?? false)) {
      setState(() => _selected = pos);
    } else {
      setState(() => _selected = null);
    }
  }

  Future<String?> _pickPromotionPiece(ChessColor color) async {
    const choices = <ChessPieceType>[
      ChessPieceType.queen,
      ChessPieceType.rook,
      ChessPieceType.bishop,
      ChessPieceType.knight,
    ];
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Превращение пешки'),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: choices.map((type) {
            return InkWell(
              onTap: () => Navigator.of(ctx).pop(type.wireName),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: widget.eInkMode
                        ? AppTheme.eInkForeground
                        : AppTheme.standardBorder,
                    width: widget.eInkMode ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: CustomPaint(
                        painter: ChessPiecePainter(
                          piece: ChessPiece(color, type),
                          eInkMode: widget.eInkMode,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      type.russianTitle,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(growable: false),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = _parseBoard();
    final myColor = ChessColor.fromWire(widget.snapshot['myColor'] as String?);
    final turn = ChessColor.fromWire(widget.snapshot['turn'] as String?);
    final statusText = (widget.snapshot['statusText'] as String?) ?? '';
    final isGameOver = widget.snapshot['isGameOver'] == true;
    final inCheckColor = widget.snapshot['inCheckColor'] as String?;
    final legalMoves = _parseLegalMoves();
    final flipped = myColor == ChessColor.black;

    final rawLast = widget.snapshot['lastMove'] as Map<String, dynamic>?;
    final lastMove = rawLast != null ? ChessMove.fromJson(rawLast) : null;

    BoardPos? checkSquare;
    if (inCheckColor != null) {
      final cc = ChessColor.fromWire(inCheckColor);
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final p = board[r][c];
          if (p != null && p.color == cc && p.type == ChessPieceType.king) {
            checkSquare = BoardPos(r, c);
          }
        }
      }
    }

    final legalTargets = <BoardPos>{};
    if (_selected != null && myColor == turn && !isGameOver) {
      final list = legalMoves[_selected!.key] ?? const <Map<String, dynamic>>[];
      for (final m in list) {
        legalTargets.add(BoardPos(m['toRow'] as int, m['toCol'] as int));
      }
    }

    final occupied = <BoardPos>{};
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        if (board[r][c] != null) {
          occupied.add(BoardPos(r, c));
        }
      }
    }

    final capturedByWhite = (widget.snapshot['capturedByWhite'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => ChessPiece.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final capturedByBlack = (widget.snapshot['capturedByBlack'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => ChessPiece.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > constraints.maxHeight * 1.15 &&
            constraints.maxWidth >= 600;

        final infoPanel = _ChessInfoPanel(
          statusText: statusText,
          myColor: myColor,
          capturedTop: flipped ? capturedByBlack : capturedByWhite,
          capturedBottom: flipped ? capturedByWhite : capturedByBlack,
          eInkMode: widget.eInkMode,
        );

        final maxBoardSide = isWide
            ? math.min(constraints.maxHeight - 16, constraints.maxWidth - 260)
            : math.min(constraints.maxWidth - 16, constraints.maxHeight - 132);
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
                width: widget.eInkMode ? 2 : 2,
              ),
            ),
            child: Stack(
              children: <Widget>[
                CustomPaint(
                  size: Size.square(boardSide),
                  painter: ChessBoardGridPainter(
                    eInkMode: widget.eInkMode,
                    flipped: flipped,
                    selectedSquare: _selected,
                    lastMoveFrom: lastMove?.from,
                    lastMoveTo: lastMove?.to,
                    checkSquare: checkSquare,
                    legalTargets: legalTargets,
                    occupiedSquares: occupied,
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
                    final piece = board[r][c];
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _handleSquareTap(
                        BoardPos(r, c),
                        board,
                        myColor,
                        turn,
                        isGameOver,
                        legalMoves,
                      ),
                      child: piece == null
                          ? const SizedBox.expand()
                          : Padding(
                              padding: const EdgeInsets.all(2),
                              child: CustomPaint(
                                painter: ChessPiecePainter(
                                  piece: piece,
                                  eInkMode: widget.eInkMode,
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

class _ChessInfoPanel extends StatelessWidget {
  const _ChessInfoPanel({
    required this.statusText,
    required this.myColor,
    required this.capturedTop,
    required this.capturedBottom,
    required this.eInkMode,
  });

  final String statusText;
  final ChessColor myColor;
  final List<ChessPiece> capturedTop;
  final List<ChessPiece> capturedBottom;
  final bool eInkMode;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: eInkMode ? AppTheme.eInkBackground : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: eInkMode ? AppTheme.eInkForeground : AppTheme.standardBorder,
          width: eInkMode ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            statusText,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Вы играете за: ${myColor.russianTitle}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          if (capturedBottom.isNotEmpty || capturedTop.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            _CapturedRow(
              label: 'Взятые фигуры:',
              pieces: <ChessPiece>[...capturedBottom, ...capturedTop],
              eInkMode: eInkMode,
            ),
          ],
        ],
      ),
    );
  }
}

class _CapturedRow extends StatelessWidget {
  const _CapturedRow({
    required this.label,
    required this.pieces,
    required this.eInkMode,
  });

  final String label;
  final List<ChessPiece> pieces;
  final bool eInkMode;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      runSpacing: 2,
      children: <Widget>[
        Text(
          '$label ',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        ...pieces.map(
          (p) => SizedBox(
            width: 20,
            height: 20,
            child: CustomPaint(
              painter: ChessPiecePainter(piece: p, eInkMode: eInkMode),
            ),
          ),
        ),
      ],
    );
  }
}
