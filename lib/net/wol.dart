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
  final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  s.broadcastEnabled = true;
  final targets = <String>{'255.255.255.255'};
  if (ip != null && RegExp(r'^\d+\.\d+\.\d+\.\d+$').hasMatch(ip)) {
    final p = ip.split('.');
    targets.add('${p[0]}.${p[1]}.${p[2]}.255');
  }
  for (var round = 0; round < 3; round++) {
    for (final t in targets) {
      for (final port in [9, 7]) {
        s.send(packet, InternetAddress(t), port);
      }
    }
    await Future.delayed(const Duration(milliseconds: 100));
  }
  s.close();
}
