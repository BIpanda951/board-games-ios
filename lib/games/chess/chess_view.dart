import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/board_hud_bar.dart';
import 'chess_models.dart';
import 'chess_painters.dart';

/// Виджет шахмат строго по компоновке Lichess:
/// максимальная доска 8×8, 1 строка соперника сверху, 1 строка игрока и ряд иконок снизу.
class ChessView extends StatefulWidget {
  const ChessView({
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
  State<ChessView> createState() => _ChessViewState();
}

class _ChessViewState extends State<ChessView> {
  BoardPos? _selected;
  bool _manualFlip = false;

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

      final originMoves =
          legalMoves[selected.key] ?? const <Map<String, dynamic>>[];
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
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: widget.eInkMode
                        ? AppTheme.eInkForeground
                        : AppTheme.standardBorder,
                    width: widget.eInkMode ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CustomPaint(
                        painter: ChessPiecePainter(
                          piece: ChessPiece(color, type),
                          eInkMode: widget.eInkMode,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      type.russianTitle,
                      style: const TextStyle(
                        fontSize: 11,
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

    final baseFlipped = myColor == ChessColor.black;
    final flipped = _manualFlip ? !baseFlipped : baseFlipped;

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

    final capturedByWhite =
        (widget.snapshot['capturedByWhite'] as List<dynamic>? ??
                const <dynamic>[])
            .map((e) => ChessPiece.fromJson(e as Map<String, dynamic>))
            .toList(growable: false);
    final capturedByBlack =
        (widget.snapshot['capturedByBlack'] as List<dynamic>? ??
                const <dynamic>[])
            .map((e) => ChessPiece.fromJson(e as Map<String, dynamic>))
            .toList(growable: false);

    final myCaptured =
        myColor == ChessColor.white ? capturedByWhite : capturedByBlack;
    final oppCaptured =
        myColor == ChessColor.white ? capturedByBlack : capturedByWhite;

    final oppColor = myColor.opposite;
    final oppCheck = inCheckColor == oppColor.wireName ? 'ШАХ' : null;
    final myCheck = isGameOver
        ? statusText
        : (inCheckColor == myColor.wireName ? 'ШАХ' : null);

    return LayoutBuilder(
      builder: (context, constraints) {
        // Резервируем место строго под две тонкие строки (36+36) и панель иконок (40) + отступы
        const hudReserve = 128.0;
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
                    statusBadge: oppCheck,
                    trailing: _MiniCapturedStrip(
                      pieces: oppCaptured,
                      eInkMode: widget.eInkMode,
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
                  const SizedBox(height: 4),
                  BoardPlayerStrip(
                    name: '${widget.myName} (${myColor.russianTitle})',
                    isTurn: !isGameOver && turn == myColor,
                    eInkMode: widget.eInkMode,
                    statusBadge: myCheck,
                    trailing: _MiniCapturedStrip(
                      pieces: myCaptured,
                      eInkMode: widget.eInkMode,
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

class _MiniCapturedStrip extends StatelessWidget {
  const _MiniCapturedStrip({
    required this.pieces,
    required this.eInkMode,
  });

  final List<ChessPiece> pieces;
  final bool eInkMode;

  @override
  Widget build(BuildContext context) {
    if (pieces.isEmpty) {
      return const SizedBox.shrink();
    }
    final shown = pieces.length > 8 ? pieces.sublist(pieces.length - 8) : pieces;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: shown
          .map(
            (p) => SizedBox(
              width: 16,
              height: 16,
              child: CustomPaint(
                painter: ChessPiecePainter(piece: p, eInkMode: eInkMode),
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}
