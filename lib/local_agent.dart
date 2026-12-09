// L'ordinateur sur lequel tourne L House pilote son propre agent tout seul :
// pas de code à saisir sur le PC fixe ni sur le Mac.
import 'dart:convert';
import 'dart:io';

import 'models.dart';
import 'net/agent_client.dart' show kAgentPort;


/// Code de l'agent installé sur cet ordinateur (null ailleurs).
String? localAgentCode() {
  final String path;
  if (Platform.isWindows) {
    path = '${Platform.environment['APPDATA']}\\Maison\\agent.json';
  } else if (Platform.isMacOS) {
    path =
        '${Platform.environment['HOME']}/Library/Application Support/L House/agent.json';
  } else {
    return null;
  }
  try {
    return (jsonDecode(File(path).readAsStringSync()) as Map)['token']
        as String?;
  } catch (_) {
    return null;
  }
}

/// L'appareil de la maison qui correspond à cet ordinateur.
Device? hostDevice(List<Device> devices) {
  if (!Platform.isWindows && !Platform.isMacOS) return null;
  final computers = devices.where((d) => d.kind == DeviceKind.computer);
  bool isMac(Device d) =>
      d.id == 'macbook' ||
      '${d.name} ${d.model}'.toLowerCase().contains(RegExp(r'mac'));
  final host = Platform.localHostname.toLowerCase().split('.').first;
  for (final d in computers) {
    if (host.isNotEmpty && d.model.toLowerCase().contains(host)) return d;
  }
  return computers
      .where((d) => Platform.isMacOS ? isMac(d) : !isMac(d))
      .firstOrNull;
}

/// Adresse de cet ordinateur sur le réseau de la maison.
Future<String?> lanAddress() async {
  try {
    final list = await NetworkInterface.list(type: InternetAddressType.IPv4);
    final all = [for (final i in list) ...i.addresses.map((a) => a.address)];
    return all.where((a) => a.startsWith('192.168.')).firstOrNull ??
        all
            .where((a) => a.startsWith('10.') || a.startsWith('172.'))
            .firstOrNull;
  } catch (_) {
    return null;
  }
}

Future<bool> _agentRunning() async {
  try {
    final s = await Socket.connect(
      '127.0.0.1',
      kAgentPort,
      timeout: const Duration(milliseconds: 600),
    );
    s.destroy();
    return true;
  } catch (_) {
    return false;
  }
}

RandomAccessFile? _appLock;

/// Windows : l'agent démarre avec l'app et s'arrête quand elle se ferme
/// (il surveille ce verrou).
Future<void> ensureWindowsAgent() async {
  if (!Platform.isWindows) return;
  if (_appLock == null) {
    try {
      final dir = Directory('${Platform.environment['APPDATA']}\\Maison')
        ..createSync(recursive: true);
      _appLock = File('${dir.path}\\app.lock').openSync(mode: FileMode.append)
        ..lockSync(FileLock.exclusive);
    } catch (_) {}
  }
  if (await _agentRunning()) return;
  // Par la tâche planifiée : l'agent tourne sans fenêtre.
  try {
    await Process.start('schtasks', [
      '/run',
      '/tn',
      'MaisonAgent',
    ], mode: ProcessStartMode.detached);
  } catch (_) {}
  for (var i = 0; i < 10; i++) {
    await Future.delayed(const Duration(milliseconds: 500));
    if (await _agentRunning()) return;
  }
  final exe = File(
    '${File(Platform.resolvedExecutable).parent.path}\\L House Agent.exe',
  );
  if (!exe.existsSync()) return;
  try {
    await Process.start(exe.path, [], mode: ProcessStartMode.detached);
  } catch (_) {}
}

/// Remplit l'adresse et le code de l'agent de cet ordinateur.
/// Renvoie true si l'appareil a changé.
Future<bool> linkLocalAgent(List<Device> devices) async {
  await ensureWindowsAgent();
  final d = hostDevice(devices);
  if (d == null) return false;
  String? code;
  for (var i = 0; i < 10 && code == null; i++) {
    code = localAgentCode();
    if (code == null) await Future.delayed(const Duration(seconds: 1));
  }
  if (code == null) return false;
  final ip = await lanAddress() ?? '127.0.0.1';
  if (d.agentToken == code && d.ip == ip) return false;
  d.agentToken = code;
  d.ip = ip;
  return true;
}

/// Cherche sur le réseau de la maison l'agent qui accepte [token]
/// (quand l'adresse IP de l'ordinateur est vide ou a changé).
Future<String?> findAgent(String token) async {
  final me = await lanAddress();
  if (me == null || token.isEmpty) return null;
  final prefix = me.substring(0, me.lastIndexOf('.') + 1);
  Future<String?> probe(String ip) async {
    try {
      final s = await Socket.connect(
        ip,
        kAgentPort,
        timeout: const Duration(milliseconds: 700),
      );
      s.destroy();
    } catch (_) {
      return null;
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 2);
    try {
      final req = await client.getUrl(
        Uri.parse('http://$ip:$kAgentPort/status?token=$token'),
      );
      final res = await req.close().timeout(const Duration(seconds: 3));
      await res.drain<void>();
      return res.statusCode == 200 ? ip : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  final found = await Future.wait([
    for (var i = 1; i < 255; i++) probe('$prefix$i'),
  ]);
  return found.whereType<String>().firstOrNull;
}
