// Détecte si un appareil répond sur le réseau, sans ping ICMP (non disponible
// sur mobile) : une connexion TCP acceptée OU refusée prouve que la machine
// est allumée ; un délai dépassé veut dire éteinte, en veille ou filtrée.
import 'dart:async';
import 'dart:io';

Future<bool> isReachable(
  String host,
  List<int> ports, {
  Duration timeout = const Duration(milliseconds: 1200),
}) async {
  if (host.isEmpty) return false;
  final attempts = ports.map((port) async {
    try {
      final s = await Socket.connect(host, port, timeout: timeout);
      s.destroy();
      return true;
    } on SocketException catch (e) {
      final code = e.osError?.errorCode;
      // ECONNREFUSED : Linux/Android 111, macOS/iOS 61, Windows 10061.
      return code == 111 || code == 61 || code == 10061;
    } catch (_) {
      return false;
    }
  });
  final results = await Future.wait(attempts);
  return results.any((r) => r);
}
