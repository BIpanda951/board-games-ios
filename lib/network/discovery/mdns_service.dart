import 'dart:async';
import 'dart:io';

import 'package:bonsoir/bonsoir.dart';

import '../../core/models/game_type.dart';
import '../../core/models/room_info.dart';

/// Обёртка mDNS / Bonjour / NSD на базе Bonsoir 7.x (_boardgames._tcp).
class MdnsService {
  static const String serviceType = '_boardgames._tcp';

  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _discoverySub;
  final Map<String, RoomInfo> _rooms = <String, RoomInfo>{};

  Future<void> startBroadcast({
    required String serviceName,
    required int port,
    required GameType gameType,
    required String roomId,
    String? fallbackHostIp,
  }) async {
    await stopBroadcast();
    try {
      final service = BonsoirService(
        name: _sanitizeServiceName(serviceName),
        type: serviceType,
        port: port,
        attributes: <String, String>{
          'game': gameType.wireName,
          'room': roomId,
          'host': serviceName,
          if (fallbackHostIp != null && fallbackHostIp.isNotEmpty)
            'ip': fallbackHostIp,
        },
      );
      final broadcast = BonsoirBroadcast(service: service);
      await broadcast.initialize();
      await broadcast.start();
      _broadcast = broadcast;
    } catch (_) {
      // Если mDNS временно недоступен, хост остаётся доступен по прямому IP:порт.
    }
  }

  Future<void> stopBroadcast() async {
    final broadcast = _broadcast;
    _broadcast = null;
    if (broadcast != null) {
      try {
        await broadcast.stop();
      } catch (_) {}
    }
  }

  Future<void> startDiscovery(
    void Function(List<RoomInfo> rooms) onRoomsChanged,
  ) async {
    await stopDiscovery();
    _rooms.clear();
    onRoomsChanged(const <RoomInfo>[]);

    try {
      final discovery = BonsoirDiscovery(type: serviceType);
      await discovery.initialize();
      _discovery = discovery;

      _discoverySub = discovery.eventStream?.listen((event) {
        switch (event) {
          case BonsoirDiscoveryServiceFoundEvent():
            unawaited(event.service.resolve(discovery.serviceResolver));
          case BonsoirDiscoveryServiceResolvedEvent():
            _upsertResolvedService(event.service, onRoomsChanged);
          case BonsoirDiscoveryServiceUpdatedEvent():
            _upsertResolvedService(event.service, onRoomsChanged);
          case BonsoirDiscoveryServiceLostEvent():
            final key = _roomKey(event.service);
            if (_rooms.remove(key) != null) {
              onRoomsChanged(_rooms.values.toList(growable: false));
            }
          default:
            break;
        }
      });

      await discovery.start();
    } catch (_) {
      // Пользователь сможет воспользоваться фолбэком ручного ввода IP:порт.
    }
  }

  Future<void> stopDiscovery() async {
    await _discoverySub?.cancel();
    _discoverySub = null;
    final discovery = _discovery;
    _discovery = null;
    if (discovery != null) {
      try {
        await discovery.stop();
      } catch (_) {}
    }
    _rooms.clear();
  }

  void _upsertResolvedService(
    BonsoirService service,
    void Function(List<RoomInfo> rooms) onRoomsChanged,
  ) {
    final ip = _pickBestAddress(service);
    if (ip == null || ip.isEmpty || service.port <= 0) {
      return;
    }

    final attrs = service.attributes;
    final roomId = attrs['room'] ?? _roomKey(service);
    final hostDeviceName =
        (attrs['host'] != null && attrs['host']!.trim().isNotEmpty)
            ? attrs['host']!.trim()
            : service.name;
    final gameType = GameType.fromWireName(attrs['game']);

    _rooms[_roomKey(service)] = RoomInfo(
      id: roomId,
      name: service.name,
      hostAddress: ip,
      port: service.port,
      gameType: gameType,
      hostDeviceName: hostDeviceName,
    );
    onRoomsChanged(_rooms.values.toList(growable: false));
  }

  String? _pickBestAddress(BonsoirService service) {
    final candidates = <String>[
      ...service.hostAddresses,
      if (service.hostAddress != null) service.hostAddress!,
      if (service.attributes['ip'] != null) service.attributes['ip']!,
    ];
    for (final raw in candidates) {
      final parsed = InternetAddress.tryParse(raw);
      if (parsed != null && parsed.type == InternetAddressType.IPv4) {
        return raw;
      }
    }
    for (final raw in candidates) {
      if (raw.trim().isNotEmpty) {
        return raw.trim();
      }
    }
    return null;
  }

  String _roomKey(BonsoirService service) {
    return service.attributes['room'] ?? '${service.name}:${service.port}';
  }

  String _sanitizeServiceName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Игровой стол';
    }
    return trimmed.length > 40 ? trimmed.substring(0, 40) : trimmed;
  }
}
