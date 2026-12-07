import 'package:board_games/core/models/game_type.dart';
import 'package:board_games/network/protocol/message_type.dart';
import 'package:board_games/network/protocol/protocol_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProtocolMessage', () {
    test('Сериализация и десериализация JSON-пакета v1', () {
      const msg = ProtocolMessage(
        type: MessageType.gameAction,
        seq: 42,
        payload: <String, dynamic>{
          'game': 'chess',
          'action': <String, dynamic>{
            'kind': 'move',
            'fromRow': 6,
            'fromCol': 4,
            'toRow': 4,
            'toCol': 4,
          },
        },
      );

      final encoded = msg.encode();
      final decoded = ProtocolMessage.tryDecode(encoded);
      expect(decoded, isNotNull);
      expect(decoded!.v, 1);
      expect(decoded.type, MessageType.gameAction);
      expect(decoded.seq, 42);
      expect(decoded.payload['game'], 'chess');
    });

    test('Отклоняет некорректный JSON или неподдерживаемую версию', () {
      expect(ProtocolMessage.tryDecode('not json'), isNull);
      expect(
        ProtocolMessage.tryDecode('{"v":99,"type":"hello","payload":{}}'),
        isNull,
      );
      expect(GameType.fromWireName('poker'), GameType.poker);
      expect(GameType.fromWireName('unknown'), GameType.chess);
    });
  });
}
