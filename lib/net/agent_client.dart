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
  final int? width, height, hz;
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
      modes = [
        for (final m in (j['modes'] as List? ?? const []))
          (m['width'] as int, m['height'] as int, m['hz'] as int),
      ];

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
      final res = await req.close().timeout(const Duration(seconds: 10));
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

  Future<void> setMode(String id, int w, int h, int hz) =>
      _call('POST', '/displays/$id/mode', {'width': w, 'height': h, 'hz': hz});

  /// shutdown, restart, sleep, lock
  Future<void> power(String action) => _call('POST', '/power/$action', {});
}
