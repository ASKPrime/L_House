// API locale Govee (« LAN Control », à activer dans l'appli Govee Home pour
// chaque appareil). UDP : découverte en multicast 239.255.255.250:4001,
// réponses sur le port 4002, commandes envoyées à l'appareil sur le port 4003.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

class GoveeDevice {
  final String ip;
  final String id;
  final String sku;
  GoveeDevice(this.ip, this.id, this.sku);
}

class GoveeState {
  final bool on;
  final int brightness; // 1..100
  final int r, g, b;
  final int kelvin; // 0 = mode couleur
  const GoveeState({
    required this.on,
    required this.brightness,
    this.r = 255,
    this.g = 255,
    this.b = 255,
    this.kelvin = 0,
  });
}

class GoveeLan {
  GoveeLan._();
  static final GoveeLan instance = GoveeLan._();

  static const _multicast = '239.255.255.250';
  RawDatagramSocket? _socket;
  final _incoming =
      StreamController<(InternetAddress, Map<String, dynamic>)>.broadcast();

  Future<RawDatagramSocket> _sock() async {
    if (_socket != null) return _socket!;
    final s = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      4002,
      reuseAddress: true,
    );
    s.broadcastEnabled = true;
    s.listen((ev) {
      if (ev != RawSocketEvent.read) return;
      final dg = s.receive();
      if (dg == null) return;
      try {
        final j = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
        _incoming.add((dg.address, j['msg'] as Map<String, dynamic>));
      } catch (_) {}
    });
    _socket = s;
    return s;
  }

  Future<void> _send(
    String ip,
    int port,
    String cmd,
    Map<String, dynamic> data,
  ) async {
    final s = await _sock();
    final payload = utf8.encode(
      jsonEncode({
        'msg': {'cmd': cmd, 'data': data},
      }),
    );
    s.send(payload, InternetAddress(ip), port);
  }

  /// Cherche les appareils Govee du réseau (nécessite le multicast ;
  /// sur iPhone, l'entitlement Apple « multicast networking »).
  Future<List<GoveeDevice>> scan({
    Duration wait = const Duration(seconds: 3),
  }) async {
    final found = <String, GoveeDevice>{};
    final sub = _incoming.stream.where((e) => e.$2['cmd'] == 'scan').listen((
      e,
    ) {
      final d = e.$2['data'] as Map<String, dynamic>;
      final ip = (d['ip'] as String?) ?? e.$1.address;
      found[ip] = GoveeDevice(ip, '${d['device'] ?? ''}', '${d['sku'] ?? ''}');
    });
    for (var i = 0; i < 3; i++) {
      await _send(_multicast, 4001, 'scan', {'account_topic': 'reserve'});
      await Future.delayed(wait ~/ 3);
    }
    await sub.cancel();
    return found.values.toList();
  }

  Future<GoveeState?> status(
    String ip, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final f = _incoming.stream
        .where((e) => e.$1.address == ip && e.$2['cmd'] == 'devStatus')
        .first
        .timeout(timeout);
    await _send(ip, 4003, 'devStatus', {});
    try {
      final e = await f;
      final d = e.$2['data'] as Map<String, dynamic>;
      final c = (d['color'] as Map?) ?? {};
      return GoveeState(
        on: d['onOff'] == 1,
        brightness: (d['brightness'] as num?)?.toInt() ?? 100,
        r: (c['r'] as num?)?.toInt() ?? 255,
        g: (c['g'] as num?)?.toInt() ?? 255,
        b: (c['b'] as num?)?.toInt() ?? 255,
        kelvin: (d['colorTemInKelvin'] as num?)?.toInt() ?? 0,
      );
    } on TimeoutException {
      return null;
    }
  }

  Future<void> power(String ip, bool on) =>
      _send(ip, 4003, 'turn', {'value': on ? 1 : 0});

  Future<void> brightness(String ip, int percent) =>
      _send(ip, 4003, 'brightness', {'value': percent.clamp(1, 100)});

  Future<void> color(String ip, int r, int g, int b) =>
      _send(ip, 4003, 'colorwc', {
        'color': {'r': r, 'g': g, 'b': b},
        'colorTemInKelvin': 0,
      });

  Future<void> whiteTemperature(String ip, int kelvin) =>
      _send(ip, 4003, 'colorwc', {
        'color': {'r': 0, 'g': 0, 'b': 0},
        'colorTemInKelvin': kelvin.clamp(2000, 9000),
      });
}
