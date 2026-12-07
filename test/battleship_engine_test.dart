import 'dart:convert';
import 'dart:math';

import 'package:board_games/core/models/player_role.dart';
import 'package:board_games/games/battleship/battleship_engine.dart';
import 'package:board_games/games/battleship/battleship_models.dart';
import 'package:flutter_test/flutter_test.dart';

List<ShipPlacement> _validFleetA() => const <ShipPlacement>[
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

List<ShipPlacement> _validFleetB() => const <ShipPlacement>[
      ShipPlacement(row: 9, col: 6, length: 4, horizontal: true),
      ShipPlacement(row: 7, col: 0, length: 3, horizontal: true),
      ShipPlacement(row: 7, col: 5, length: 3, horizontal: true),
      ShipPlacement(row: 5, col: 0, length: 2, horizontal: true),
      ShipPlacement(row: 5, col: 4, length: 2, horizontal: true),
      ShipPlacement(row: 5, col: 8, length: 2, horizontal: true),
      ShipPlacement(row: 3, col: 0, length: 1, horizontal: true),
      ShipPlacement(row: 3, col: 2, length: 1, horizontal: true),
      ShipPlacement(row: 3, col: 4, length: 1, horizontal: true),
      ShipPlacement(row: 3, col: 6, length: 1, horizontal: true),
    ];

void main() {
  group('BattleshipEngine', () {
    test('Запрет касания кораблей углами и валидация авторасстановки', () {
      final touching = List<ShipPlacement>.from(_validFleetA());
      // Ставим 1-палубный корабль диагонально вплотную (1,4) к 4-палубному (0,0..3)
      touching[6] = const ShipPlacement(row: 1, col: 4, length: 1, horizontal: true);
      expect(BattleshipEngine.validateFleet(touching), isNotNull);

      for (var seed = 0; seed < 15; seed++) {
        final fleet = BattleshipEngine.autoPlaceFleet(Random(seed));
        expect(BattleshipEngine.validateFleet(fleet), isNull);
      }
    });

    test('Приватность снимка: клиент не получает координаты неподбитых кораблей хоста', () {
      final engine = BattleshipEngine();
      expect(
        engine.applyAction(PlayerRole.host, <String, dynamic>{
          'kind': 'place_fleet',
          'ships': _validFleetA().map((s) => s.toJson()).toList(),
        }).ok,
        isTrue,
      );
      expect(
        engine.applyAction(PlayerRole.guest, <String, dynamic>{
          'kind': 'place_fleet',
          'ships': _validFleetB().map((s) => s.toJson()).toList(),
        }).ok,
        isTrue,
      );

      final guestSnapshot = engine.serializeForRole(PlayerRole.guest);
      expect(guestSnapshot['enemySunkShips'], isEmpty);
      // Убеждаемся, что в JSON-снимке гостя нет 4-палубного корабля хоста на (0,0)
      final encoded = jsonEncode(guestSnapshot);
      expect(
        encoded.contains('"row":0,"col":0,"length":4,"horizontal":true'),
        isFalse,
      );
    });

    test('Автоматический ореол вокруг потопленного корабля и победа', () {
      final engine = BattleshipEngine();
      engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'place_fleet',
        'ships': _validFleetA().map((s) => s.toJson()).toList(),
      });
      engine.applyAction(PlayerRole.guest, <String, dynamic>{
        'kind': 'place_fleet',
        'ships': _validFleetB().map((s) => s.toJson()).toList(),
      });

      // Хост топит 1-палубный корабль гостя на (3,0)
      final hit = engine.applyAction(PlayerRole.host, <String, dynamic>{
        'kind': 'fire',
        'row': 3,
        'col': 0,
      });
      expect(hit.ok, isTrue);

      final hostView = engine.serializeForRole(PlayerRole.host);
      final enemyGrid = hostView['enemyGrid'] as List<dynamic>;
      expect((enemyGrid[3] as List<dynamic>)[0], 'sunk');
      expect((enemyGrid[2] as List<dynamic>)[0], 'halo');
      expect((enemyGrid[2] as List<dynamic>)[1], 'halo');
      expect((enemyGrid[3] as List<dynamic>)[1], 'halo');
      expect((enemyGrid[4] as List<dynamic>)[0], 'halo');
      expect((enemyGrid[4] as List<dynamic>)[1], 'halo');
      // Дополнительный ход сохраняется за хостом
      expect(hostView['isMyTurn'], isTrue);

      // Добиваем все остальные корабли гостя
      for (final ship
          in _validFleetB().where((s) => !(s.row == 3 && s.col == 0))) {
        for (final c in ship.cells) {
          expect(
            engine.applyAction(PlayerRole.host, <String, dynamic>{
              'kind': 'fire',
              'row': c.row,
              'col': c.col,
            }).ok,
            isTrue,
          );
        }
      }

      expect(engine.isGameOver, isTrue);
      expect(engine.winner, PlayerRole.host);
    });
  });
}
