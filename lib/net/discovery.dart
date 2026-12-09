// Découverte des TV Android / Google TV via Bonjour (mDNS), avec les API
// natives de chaque système (pas besoin de l'entitlement multicast sur iOS).
import 'dart:async';

import 'package:bonsoir/bonsoir.dart';

class FoundTv {
  final String name;
  final String ip;
  FoundTv(this.name, this.ip);
}

Future<List<FoundTv>> discoverAndroidTvs({
  Duration wait = const Duration(seconds: 5),
}) async {
  final found = <String, FoundTv>{};
  final discovery = BonsoirDiscovery(type: '_androidtvremote2._tcp');
  try {
    await discovery.initialize();
    final sub = discovery.eventStream!.listen((event) {
      switch (event) {
        case BonsoirDiscoveryServiceFoundEvent():
          event.service.resolve(discovery.serviceResolver);
        case BonsoirDiscoveryServiceResolvedEvent():
          final ip = event.service.hostAddresses
              .where((a) => a.contains('.') && !a.contains(':'))
              .firstOrNull;
          if (ip != null) found[ip] = FoundTv(event.service.name, ip);
        default:
          break;
      }
    });
    await discovery.start();
    await Future.delayed(wait);
    await sub.cancel();
  } catch (_) {
    // découverte indisponible sur cette plateforme : on renvoie ce qu'on a
  } finally {
    try {
      await discovery.stop();
    } catch (_) {}
  }
  return found.values.toList();
}
