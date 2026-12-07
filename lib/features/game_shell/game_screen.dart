import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/game_type.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/confirm_exit_dialog.dart';
import '../../core/widgets/game_pause_menu.dart';
import '../../core/widgets/reconnect_banner.dart';
import '../../games/battleship/battleship_view.dart';
import '../../games/checkers/checkers_view.dart';
import '../../games/chess/chess_view.dart';
import '../../games/durak/durak_view.dart';
import '../../games/munchkin/munchkin_view.dart';
import '../../games/poker/poker_view.dart';
import '../../games/uno101/uno101_view.dart';
import '../../network/session/game_session_controller.dart';

/// Общая оболочка активной партии (пауза, баннер 60 с, ничья/сдача/реванш, PopScope).
class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  bool _drawDialogOpen = false;
  bool _rematchDialogOpen = false;
  bool _poppingBackToLobby = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.watch<GameSessionController>();

    if (!_poppingBackToLobby &&
        (session.phase == SessionPhase.hostingLobby ||
            session.phase == SessionPhase.joiningLobby)) {
      _poppingBackToLobby = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pop();
        }
      });
      return;
    }

    if (session.errorNotice != null || session.bannerNotice != null) {
      final msg = session.errorNotice ?? session.bannerNotice!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
        context.read<GameSessionController>().clearNotices();
      });
    }

    if (session.incomingDrawOffer && !_drawDialogOpen) {
      _drawDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _showDrawDialog());
    }

    if (session.incomingRematchOffer && !_rematchDialogOpen) {
      _rematchDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _showRematchDialog());
    }
  }

  Future<void> _showDrawDialog() async {
    if (!mounted) {
      _drawDialogOpen = false;
      return;
    }
    final accept = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Предложение ничьей'),
        content: const Text('Соперник предлагает завершить партию ничьей.'),
        actions: <Widget>[
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Отклонить'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Принять ничью'),
          ),
        ],
      ),
    );
    _drawDialogOpen = false;
    if (mounted) {
      context.read<GameSessionController>().respondDraw(accept == true);
    }
  }

  Future<void> _showRematchDialog() async {
    if (!mounted) {
      _rematchDialogOpen = false;
      return;
    }
    final accept = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Реванш'),
        content: const Text('Соперник предлагает сыграть ещё раз со сменой сторон.'),
        actions: <Widget>[
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Отказаться'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Играть ещё'),
          ),
        ],
      ),
    );
    _rematchDialogOpen = false;
    if (mounted) {
      context.read<GameSessionController>().respondRematch(accept == true);
    }
  }

  Future<void> _confirmAndExit() async {
    final confirmed = await showConfirmExitDialog(context);
    if (!confirmed || !mounted) {
      return;
    }
    await context.read<GameSessionController>().leaveRoom();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<GameSessionController>();
    final eInk = context.watch<SettingsController>().eInkMode;
    final snapshot = session.currentSnapshot;
    final isGameOver = snapshot != null && snapshot['isGameOver'] == true;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _confirmAndExit();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(session.selectedGame.russianTitle),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Выйти',
            onPressed: _confirmAndExit,
          ),
          actions: <Widget>[
            IconButton(
              icon: const Icon(Icons.menu),
              tooltip: 'Меню игры',
              onPressed: () => showGamePauseMenu(
                context: context,
                eInkMode: eInk,
                isHost: session.isHost,
                supportsDrawOffer: session.selectedGame.supportsDrawOffer,
                isGameOver: isGameOver,
                onOfferDraw: () => session.offerDraw(),
                onResign: () => session.resign(),
                onSwitchGame: () => session.returnToLobby(),
                onExitRoom: _confirmAndExit,
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              if (session.reconnectSecondsLeft != null)
                ReconnectBanner(
                  isHost: session.isHost,
                  secondsLeft: session.reconnectSecondsLeft!,
                  eInkMode: eInk,
                ),
              if (session.opponentLeftLobby)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: eInk
                        ? AppTheme.eInkDarkSquare
                        : const Color(0xFFFFE5E5),
                    border: Border(
                      bottom: BorderSide(
                        color: eInk ? Colors.black : Colors.redAccent,
                        width: eInk ? 2 : 1,
                      ),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          'Соперник покинул стол.',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          await session.leaveRoom();
                          if (context.mounted) {
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst);
                          }
                        },
                        child: const Text('В меню'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: snapshot == null
                    ? const Center(
                        child: Text('Загрузка состояния игры...'),
                      )
                    : _buildGameView(
                        session,
                        snapshot,
                        eInk,
                      ),
              ),
              if (isGameOver && !session.opponentLeftLobby)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: eInk ? AppTheme.eInkBackground : Colors.white,
                    border: Border(
                      top: BorderSide(
                        color: eInk ? Colors.black : AppTheme.standardBorder,
                        width: eInk ? 2 : 1,
                      ),
                    ),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed: session.outgoingRematchOfferPending
                            ? null
                            : () => session.requestRematch(),
                        icon: const Icon(Icons.replay),
                        label: Text(
                          session.outgoingRematchOfferPending
                              ? 'Ожидаем ответ на реванш...'
                              : 'Реванш',
                        ),
                      ),
                      if (session.isHost)
                        OutlinedButton.icon(
                          onPressed: () => session.returnToLobby(),
                          icon: const Icon(Icons.swap_horiz),
                          label: const Text('Сменить игру'),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGameView(
    GameSessionController session,
    Map<String, dynamic> snapshot,
    bool eInk,
  ) {
    final myName = session.isHost ? session.hostName : session.guestName;
    final opponentName = session.isHost ? session.guestName : session.hostName;
    final safeMy = myName.trim().isEmpty ? 'Вы' : myName;
    final safeOpp = opponentName.trim().isEmpty ? 'Соперник' : opponentName;
    final isGameOver = snapshot['isGameOver'] == true;

    void openMenu() {
      showGamePauseMenu(
        context: context,
        eInkMode: eInk,
        isHost: session.isHost,
        supportsDrawOffer: session.selectedGame.supportsDrawOffer,
        isGameOver: isGameOver,
        onOfferDraw: () => session.offerDraw(),
        onResign: () => session.resign(),
        onSwitchGame: () => session.returnToLobby(),
        onExitRoom: _confirmAndExit,
      );
    }

    switch (session.selectedGame) {
      case GameType.chess:
        return ChessView(
          snapshot: snapshot,
          eInkMode: eInk,
          myName: safeMy,
          opponentName: safeOpp,
          onAction: session.sendGameAction,
          onResign: () => session.resign(),
          onOfferDraw: () => session.offerDraw(),
          onOpenMenu: openMenu,
        );
      case GameType.checkers:
        return CheckersView(
          snapshot: snapshot,
          eInkMode: eInk,
          myName: safeMy,
          opponentName: safeOpp,
          onAction: session.sendGameAction,
          onResign: () => session.resign(),
          onOfferDraw: () => session.offerDraw(),
          onOpenMenu: openMenu,
        );
      case GameType.battleship:
        return BattleshipView(
          snapshot: snapshot,
          eInkMode: eInk,
          onAction: session.sendGameAction,
        );
      case GameType.poker:
        return PokerView(
          snapshot: snapshot,
          eInkMode: eInk,
          myName: safeMy,
          opponentName: safeOpp,
          onAction: session.sendGameAction,
        );
      case GameType.durak:
        return DurakView(
          snapshot: snapshot,
          eInkMode: eInk,
          myName: safeMy,
          opponentName: safeOpp,
          onAction: session.sendGameAction,
        );
      case GameType.uno101:
        return Uno101View(
          snapshot: snapshot,
          eInkMode: eInk,
          myName: safeMy,
          opponentName: safeOpp,
          onAction: session.sendGameAction,
        );
      case GameType.munchkin:
        return MunchkinView(
          snapshot: snapshot,
          eInkMode: eInk,
          myName: safeMy,
          opponentName: safeOpp,
          onAction: session.sendGameAction,
        );
    }
  }
}
