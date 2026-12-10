// Wake-on-LAN : « paquet magique » envoyé en broadcast UDP (ports 9 et 7).
import 'dart:io';
import 'dart:typed_data';

List<int>? parseMac(String mac) {
  final hex = mac.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
  if (hex.length != 12) return null;
  return [
    for (var i = 0; i < 12; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ];
}

Uint8List magicPacket(List<int> mac) {
  final b = BytesBuilder();
  b.add(List.filled(6, 0xff));
  for (var i = 0; i < 16; i++) {
    b.add(mac);
  }
  return b.toBytes();
}

/// Envoie le paquet magique. [ip] (optionnel) sert à viser aussi le broadcast
/// du sous-réseau (ex. 192.168.1.255), plus fiable sur certaines box.
Future<void> wakeOnLan(String mac, {String? ip}) async {
  final bytes = parseMac(mac);
  if (bytes == null) throw ArgumentError('Adresse MAC invalide');
  final packet = magicPacket(bytes);
  final targets = <String>{'255.255.255.255'};
  final isIp = ip != null && RegExp(r'^\d+\.\d+\.\d+\.\d+$').hasMatch(ip);
  if (isIp) {
    final p = ip.split('.');
    targets.add('${p[0]}.${p[1]}.${p[2]}.255');
  }
  // Un envoi par carte réseau (Wi-Fi, Ethernet) : macOS n'envoie sinon le
  // broadcast que sur une seule interface.
  final sockets = <RawDatagramSocket>[];
  try {
    final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    for (final i in ifaces) {
      for (final a in i.addresses) {
        if (a.isLoopback) continue;
        try {
          final s = await RawDatagramSocket.bind(a, 0)
            ..broadcastEnabled = true;
          sockets.add(s);
          final p = a.address.split('.');
          targets.add('${p[0]}.${p[1]}.${p[2]}.255');
        } catch (_) {}
      }
    }
  } catch (_) {}
  if (sockets.isEmpty) {
    sockets.add(
      await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0)
        ..broadcastEnabled = true,
    );
  }
  for (var round = 0; round < 3; round++) {
    for (final s in sockets) {
      for (final t in [...targets, if (isIp) ip]) {
        for (final port in [9, 7]) {
          try {
            s.send(packet, InternetAddress(t), port);
          } catch (_) {}
        }
      }
    }
    await Future.delayed(const Duration(milliseconds: 100));
  }
  for (final s in sockets) {
    s.close();
  }
}

/// Port du relais de réveil (décodeur ou Raspberry Pi à la maison) : il
/// rediffuse le paquet magique sur le réseau local. Sert depuis la 5G, où le
/// broadcast ne traverse pas le VPN.
const kWakeRelayPort = 9009;

Future<void> wakeViaRelay(String mac, String relay) async {
  final bytes = parseMac(mac);
  if (bytes == null) return;
  final packet = magicPacket(bytes);
  final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  try {
    for (var i = 0; i < 3; i++) {
      s.send(packet, InternetAddress(relay), kWakeRelayPort);
      await Future.delayed(const Duration(milliseconds: 100));
    }
  } finally {
    s.close();
  }
}
