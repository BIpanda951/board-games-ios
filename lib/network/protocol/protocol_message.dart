import 'dart:convert';

/// Единая обёртка сообщения WebSocket JSON-протокола.
class ProtocolMessage {
  const ProtocolMessage({
    this.v = currentVersion,
    required this.type,
    this.seq = 0,
    this.payload = const <String, dynamic>{},
  });

  static const int currentVersion = 1;

  final int v;
  final String type;
  final int seq;
  final Map<String, dynamic> payload;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'v': v,
      'type': type,
      'seq': seq,
      'payload': payload,
    };
  }

  String encode() => jsonEncode(toJson());

  static ProtocolMessage? tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final version = decoded['v'];
      final type = decoded['type'];
      if (version is! int || version != currentVersion || type is! String) {
        return null;
      }
      final seq = decoded['seq'];
      final payload = decoded['payload'];
      return ProtocolMessage(
        v: version,
        type: type,
        seq: seq is int ? seq : 0,
        payload: payload is Map<String, dynamic>
            ? payload
            : const <String, dynamic>{},
      );
    } catch (_) {
      return null;
    }
  }
}
