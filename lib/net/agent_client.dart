// Client de l'agent Maison installé sur les PC Windows (port 47800).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

const kAgentPort = 47800;

class AgentException implements Exception {
  final String message;
  AgentException(this.message);
  @override
  String toString() => message;
}

class PcDisplay {
  final String id;
  final String name;
  final bool active;
  final bool primary;
  final String connection;
  final int? width, height, hz, x, y;
  final int? inches; // diagonale lue dans l'EDID (Windows)
  final List<(int, int, int)> modes;

  PcDisplay.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      name = j['name'],
      active = j['active'] == true,
      primary = j['primary'] == true,
      connection = j['connection'] ?? '',
      width = j['width'],
      height = j['height'],
      hz = j['hz'],
      x = j['x'],
      y = j['y'],
      inches = j['inches'],
      modes = [
        for (final m in (j['modes'] as List? ?? const []))
          (m['width'] as int, m['height'] as int, m['hz'] as int),
      ];

  /// Une télévision branchée au PC (nom ou grande diagonale).
  bool get looksLikeTv =>
      RegExp(
        r'\btv\b|tcl|bravia|hisense',
        caseSensitive: false,
      ).hasMatch(name) ||
      (inches ?? 0) >= 40;

  bool get portrait => (height ?? 0) > (width ?? 1);

  String get resolution => width == null ? '' : '$width × $height · $hz Hz';
}

class AgentClient {
  final String host;
  final String token;
  AgentClient(this.host, this.token);

  Future<dynamic> _call(
    String method,
    String path, [
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 10),
  ]) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await client.openUrl(
        method,
        Uri.parse('http://$host:$kAgentPort$path'),
      );
      req.headers.set('authorization', 'Bearer $token');
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(body));
      }
      final res = await req.close().timeout(timeout);
      final text = await utf8.decoder.bind(res).join();
      final data = text.isEmpty ? null : jsonDecode(text);
      if (res.statusCode == 401) {
        throw AgentException('Code de l\'agent incorrect');
      }
      if (res.statusCode >= 400) {
        throw AgentException(
          data is Map ? '${data['error']}' : 'Erreur ${res.statusCode}',
        );
      }
      return data;
    } on TimeoutException {
      throw AgentException('Le PC ne répond pas');
    } on SocketException {
      throw AgentException(
        'Agent injoignable : le PC est éteint ou l\'agent n\'est pas lancé',
      );
    } finally {
      client.close();
    }
  }

  Future<List<PcDisplay>> displays() async => [
    for (final d in await _call('GET', '/displays') as List)
      PcDisplay.fromJson(d as Map<String, dynamic>),
  ];

  Future<void> setDisplay(String id, bool on) =>
      _call('POST', '/displays/$id/${on ? 'enable' : 'disable'}', {});

  /// Duplique l'écran [of] sur l'écran [id].
  Future<void> cloneDisplay(String id, String of) =>
      _call('POST', '/displays/$id/clone', {'of': of});

  /// [main] principal, [left] collé à sa gauche.
  Future<void> arrangeDesk(String main, String left) =>
      _call('POST', '/layout/desk', {'main': main, 'left': left});

  /// Chaque écran à sa fréquence maximale (Windows).
  /// [caps] : fréquence maximale par écran (id → Hz).
  Future<void> maxRefresh([Map<String, int> caps = const {}]) =>
      _call('POST', '/displays/max-refresh', {'caps': caps});

  Future<void> setMode(String id, int w, int h, int hz) =>
      _call('POST', '/displays/$id/mode', {'width': w, 'height': h, 'hz': hz});

  Uri streamUri(
    String displayId, {
    int width = 480,
    int fps = 8,
    int quality = 65,
  }) => Uri.parse(
    'http://$host:$kAgentPort/displays/$displayId/stream?w=$width&fps=$fps&q=$quality&token=$token',
  );

  static final HttpClient _input = HttpClient()
    ..connectionTimeout = const Duration(seconds: 2);

  static final _sockets = <String, WebSocket>{};
  static final _opening = <String, Future<WebSocket?>>{};

  Future<WebSocket?> _socket() {
    final key = '$host|$token';
    final ws = _sockets[key];
    if (ws != null && ws.closeCode == null) return Future.value(ws);
    return _opening[key] ??=
        WebSocket.connect('ws://$host:$kAgentPort/input/ws?token=$token')
            .timeout(const Duration(seconds: 3))
            .then<WebSocket?>((ws) {
              ws.pingInterval = const Duration(seconds: 10);
              return _sockets[key] = ws;
            })
            .catchError((Object _) => null)
            .whenComplete(() => _opening.remove(key));
  }

  /// Souris/clavier : par WebSocket (ordre garanti, réactif), sinon HTTP.
  Future<void> input(Map<String, dynamic> event) async {
    final ws = await _socket();
    if (ws != null) {
      ws.add(jsonEncode(event));
      return;
    }
    try {
      final req = await _input.postUrl(
        Uri.parse('http://$host:$kAgentPort/input'),
      );
      req.headers.set('authorization', 'Bearer $token');
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(event));
      final res = await req.close();
      await res.drain<void>();
    } catch (_) {}
  }

  /// shutdown, restart, sleep, lock
  /// Sorties audio et appareils Bluetooth de l'ordinateur.
  Future<AudioState> audio() async => AudioState.fromJson(
    await _call('GET', '/audio', null, const Duration(seconds: 25))
        as Map<String, dynamic>,
  );

  Future<void> setOutput(String id) =>
      _call('POST', '/audio/output', {'id': id}, const Duration(seconds: 25));

  Future<void> bluetooth(String address, bool connect) => _call(
    'POST',
    '/bluetooth/$address/${connect ? 'connect' : 'disconnect'}',
    {},
    const Duration(seconds: 30),
  );

  /// Fait envoyer le réveil réseau par cet ordinateur (relais).
  Future<void> wol(String mac, String ip) =>
      _call('POST', '/wol', {'mac': mac, 'ip': ip}, const Duration(seconds: 4));

  /// État de la session : {'locked': bool, 'screenOff': bool, …}.
  Future<Map<String, dynamic>> status() async =>
      (await _call('GET', '/status')) as Map<String, dynamic>;

  Future<void> power(String action) => _call('POST', '/power/$action', {});

  // ── Partage de fichiers ──────────────────────────────────────────────

  Uri _files(String path, Map<String, String> query) => Uri(
    scheme: 'http',
    host: host,
    port: kAgentPort,
    path: '/files$path',
    queryParameters: query.isEmpty ? null : query,
  );

  /// Envoie un fichier : dans les Téléchargements de cet ordinateur, ou
  /// dans sa boîte d'envoi pour le téléphone [phone].
  Future<void> sendFile(
    String fileName,
    int total,
    Stream<List<int>> data, {
    required String from,
    String? phone,
    void Function(int sent, int total)? onProgress,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.postUrl(
        phone == null
            ? _files('', {'name': fileName, 'from': from})
            : _files('/outbox', {'name': fileName, 'phone': phone}),
      );
      req.headers.set('authorization', 'Bearer $token');
      req.headers.contentType = ContentType.binary;
      req.contentLength = total;
      var sent = 0;
      await req.addStream(
        data.map((chunk) {
          sent += chunk.length;
          onProgress?.call(sent, total);
          return chunk;
        }),
      );
      final res = await req.close().timeout(const Duration(minutes: 2));
      final text = await utf8.decoder.bind(res).join();
      if (res.statusCode >= 400) {
        final data = text.isEmpty ? null : jsonDecode(text);
        throw AgentException(
          data is Map ? '${data['error']}' : 'Erreur ${res.statusCode}',
        );
      }
    } on TimeoutException {
      throw AgentException('L\'ordinateur ne répond pas');
    } on SocketException {
      throw AgentException('Ordinateur injoignable');
    } on HttpException {
      throw AgentException('Envoi interrompu');
    } finally {
      client.close(force: true);
    }
  }

  /// Fichiers reçus récemment par cet ordinateur.
  Future<List<Map<String, dynamic>>> receivedFiles() async {
    final j = await _call('GET', '/files/received') as Map;
    return [for (final f in j['files'] as List) f as Map<String, dynamic>];
  }

  /// Téléphones connus de cet ordinateur (ils viennent chercher leurs fichiers).
  Future<List<Map<String, dynamic>>> phones() async => [
    for (final p in await _call('GET', '/files/phones') as List)
      p as Map<String, dynamic>,
  ];

  /// Fichiers en attente pour ce téléphone (et signale sa présence).
  Future<List<Map<String, dynamic>>> inbox(String phone, String name) async {
    final q = 'phone=$phone&name=${Uri.encodeQueryComponent(name)}';
    return [
      for (final f
          in await _call(
                'GET',
                '/files/inbox?$q',
                null,
                const Duration(seconds: 4),
              )
              as List)
        f as Map<String, dynamic>,
    ];
  }

  /// Télécharge un fichier en attente dans [dest], puis le retire de la boîte.
  Future<void> fetchInbox(
    String phone,
    String id,
    File dest, {
    void Function(int got, int total)? onProgress,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    final part = File('${dest.path}.part');
    try {
      final req = await client.getUrl(_files('/inbox/$id', {'phone': phone}));
      req.headers.set('authorization', 'Bearer $token');
      final res = await req.close().timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw AgentException('Fichier indisponible (${res.statusCode})');
      }
      final total = res.contentLength;
      var got = 0;
      final sink = part.openWrite();
      try {
        await for (final chunk in res) {
          got += chunk.length;
          sink.add(chunk);
          onProgress?.call(got, total);
        }
      } finally {
        await sink.close();
      }
      if (total >= 0 && got != total) {
        throw AgentException('Réception interrompue');
      }
      await part.rename(dest.path);
    } on TimeoutException {
      throw AgentException('L\'ordinateur ne répond pas');
    } on SocketException {
      throw AgentException('Ordinateur injoignable');
    } on HttpException {
      throw AgentException('Réception interrompue');
    } finally {
      client.close(force: true);
      if (part.existsSync()) {
        try {
          part.deleteSync();
        } catch (_) {}
      }
    }
    final client2 = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client2.deleteUrl(
        _files('/inbox/$id', {'phone': phone}),
      );
      req.headers.set('authorization', 'Bearer $token');
      await (await req.close()).drain<void>();
    } catch (_) {
    } finally {
      client2.close();
    }
  }
}

class AudioOutput {
  final String id, name;
  final bool isDefault;
  AudioOutput(this.id, this.name, this.isDefault);
}

class BtDevice {
  final String address, name, kind; // kind : audio | controller | other
  final bool connected;
  BtDevice(this.address, this.name, this.kind, this.connected);
}

class AudioState {
  final List<AudioOutput> outputs;
  final List<BtDevice> bluetooth;
  AudioState(this.outputs, this.bluetooth);

  AudioOutput? get current => outputs.where((o) => o.isDefault).firstOrNull;

  factory AudioState.fromJson(Map<String, dynamic> j) => AudioState(
    [
      for (final o in (j['outputs'] as List? ?? const []))
        AudioOutput('${o['id']}', '${o['name']}', o['default'] == true),
    ],
    [
      for (final b in (j['bluetooth'] as List? ?? const []))
        if ('${b['kind']}' != 'other')
          BtDevice(
            '${b['address']}',
            '${b['name']}',
            '${b['kind']}',
            b['connected'] == true,
          ),
    ],
  );
}
