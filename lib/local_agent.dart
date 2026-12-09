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

/// Windows : relance l'agent (installé à côté de l'app) s'il ne tourne pas.
Future<void> ensureWindowsAgent() async {
  if (!Platform.isWindows || await _agentRunning()) return;
  final dir = File(Platform.resolvedExecutable).parent.path;
  final exe = File('$dir\\L House Agent.exe');
  if (!exe.existsSync()) return;
  try {
    await Process.start(exe.path, [], mode: ProcessStartMode.detached);
  } catch (_) {}
}

/// Remplit l'adresse et le code de l'agent de cet ordinateur.
/// Renvoie true si l'appareil a changé.
Future<bool> linkLocalAgent(List<Device> devices) async {
  final d = hostDevice(devices);
  if (d == null) return false;
  await ensureWindowsAgent();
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
