// Partage de fichiers entre les appareils de la maison (façon LocalSend).
//
// Vers un ordinateur : envoi direct à son agent, le fichier arrive dans ses
// Téléchargements. Vers un téléphone : le fichier attend dans la boîte
// d'envoi de cet ordinateur, et l'app du téléphone vient le chercher (toutes
// les quelques secondes tant qu'elle est ouverte) pour le ranger dans ses
// Téléchargements.
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding, AppLifecycleState;
import 'package:maison_agent/files.dart' show safeName, uniqueFile;
import 'package:shared_preferences/shared_preferences.dart';

import 'local_agent.dart';
import 'models.dart';
import 'net/agent_client.dart';
import 'store.dart';

/// Un fichier à envoyer (choisi ou glissé).
class ShareFile {
  final String name;
  final int size;
  final Stream<List<int>> Function() open;
  ShareFile(this.name, this.size, this.open);

  factory ShareFile.path(String path) {
    final f = File(path);
    return ShareFile(f.uri.pathSegments.last, f.lengthSync(), f.openRead);
  }
}

/// Un destinataire : un ordinateur, ou un téléphone (vu depuis un ordinateur).
class ShareTarget {
  final String id;
  final String name;
  final bool isPhone;
  final bool online;
  final Device? computer;
  ShareTarget.computer(Device d, this.online)
    : id = d.id,
      name = d.name,
      isPhone = false,
      computer = d;
  ShareTarget.phone(this.id, this.name, this.online)
    : isPhone = true,
      computer = null;
}

class Transfer {
  final String name;
  final String peer; // destinataire ou expéditeur
  final bool incoming;
  final int total;
  int done = 0;
  bool finished = false;
  String? error;
  final DateTime at = DateTime.now();
  Transfer(this.name, this.peer, this.incoming, this.total);

  double get progress => total <= 0 ? (finished ? 1 : 0) : done / total;
}

bool get isPhoneApp => Platform.isAndroid || Platform.isIOS;

class ShareCenter extends ChangeNotifier {
  final HomeStore store;
  ShareCenter(this.store) {
    if (isPhoneApp) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) => _poll());
      Future.delayed(const Duration(seconds: 2), _poll);
    }
  }

  Timer? _timer;
  final transfers = <Transfer>[];
  List<Map<String, dynamic>> phones = const [];
  List<Map<String, dynamic>> receivedOnPc = const [];
  String? savedTo; // téléphone : dossier où arrivent les fichiers

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ── Identité du téléphone ─────────────────────────────────────────────

  String? _phoneId;
  Future<String> phoneId() async {
    if (_phoneId != null) return _phoneId!;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('share.phoneId');
    if (id == null) {
      final r = Random.secure();
      id = List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join();
      await prefs.setString('share.phoneId', id);
    }
    return _phoneId = id;
  }

  String get phoneName {
    final p = store.profile?.name;
    return p == null || p.isEmpty ? 'Téléphone' : 'Téléphone de $p';
  }

  String get myName {
    if (isPhoneApp) return phoneName;
    return hostDevice(store.devices)?.name ?? Platform.localHostname;
  }

  // ── Destinataires ─────────────────────────────────────────────────────

  AgentClient? get _localAgent {
    final code = localAgentCode();
    return code == null ? null : AgentClient('127.0.0.1', code);
  }

  List<ShareTarget> targets() {
    final me = hostDevice(store.devices);
    final list = <ShareTarget>[
      for (final d in store.devices)
        if (d.kind == DeviceKind.computer && store.hasAgent(d) && d.id != me?.id)
          ShareTarget.computer(
            d,
            store.status[d.id] != OnlineStatus.offline,
          ),
    ];
    if (!isPhoneApp) {
      for (final p in phones) {
        final seen = DateTime.tryParse('${p['seen']}');
        list.add(
          ShareTarget.phone(
            '${p['id']}',
            '${p['name']}',
            seen != null && DateTime.now().difference(seen).inSeconds < 30,
          ),
        );
      }
    }
    return list;
  }

  /// Ordinateur : téléphones connus et fichiers reçus (agent de ce PC).
  Future<void> refreshDesktop() async {
    final a = _localAgent;
    if (a == null) return;
    try {
      phones = await a.phones();
      receivedOnPc = await a.receivedFiles();
      notifyListeners();
    } catch (_) {}
  }

  // ── Envoi ─────────────────────────────────────────────────────────────

  void _add(Transfer t) {
    transfers.insert(0, t);
    if (transfers.length > 40) transfers.removeLast();
    notifyListeners();
  }

  Future<void> send(ShareTarget target, List<ShareFile> files) async {
    final AgentClient client;
    if (target.isPhone) {
      final a = _localAgent;
      if (a == null) throw AgentException('Agent de cet ordinateur absent');
      client = a;
    } else {
      client = store.agent(target.computer!);
    }
    final from = myName;
    for (final f in files) {
      final t = Transfer(f.name, target.name, false, f.size);
      _add(t);
      try {
        var last = DateTime(0);
        await client.sendFile(
          f.name,
          f.size,
          f.open(),
          from: from,
          phone: target.isPhone ? target.id : null,
          onProgress: (sent, _) {
            t.done = sent;
            final now = DateTime.now();
            if (now.difference(last).inMilliseconds > 150) {
              last = now;
              notifyListeners();
            }
          },
        );
        t.done = f.size;
      } catch (e) {
        t.error = '$e';
      }
      t.finished = true;
      notifyListeners();
    }
    if (target.isPhone) unawaited(refreshDesktop());
  }

  // ── Réception sur le téléphone ────────────────────────────────────────

  bool _polling = false;

  Future<String> _downloadDir() async {
    // Dossier Téléchargements public, sinon celui de l'app.
    for (final dir in [
      '/storage/emulated/0/Download',
      '/storage/emulated/0/Android/data/fr.alexis.maison.maison/files/Download',
    ]) {
      try {
        final d = Directory(dir);
        await d.create(recursive: true);
        final probe = File('$dir/.lhouse');
        await probe.writeAsString('');
        await probe.delete();
        return dir;
      } catch (_) {}
    }
    throw AgentException('Impossible d\'écrire dans Téléchargements');
  }

  Future<void> _poll() async {
    if (_polling || !Platform.isAndroid) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _polling = true;
    try {
      final id = await phoneId();
      for (final d in store.devices) {
        if (d.kind != DeviceKind.computer || !store.hasAgent(d)) continue;
        if (store.status[d.id] == OnlineStatus.offline) continue;
        final client = store.agent(d);
        List<Map<String, dynamic>> files;
        try {
          files = await client.inbox(id, phoneName);
        } catch (_) {
          continue;
        }
        for (final f in files) {
          final t = Transfer(
            '${f['name']}',
            d.name,
            true,
            (f['size'] as num?)?.toInt() ?? 0,
          );
          _add(t);
          try {
            final dir = savedTo ??= await _downloadDir();
            final dest = uniqueFile(dir, safeName(t.name));
            var last = DateTime(0);
            await client.fetchInbox(
              id,
              '${f['id']}',
              dest,
              onProgress: (got, _) {
                t.done = got;
                final now = DateTime.now();
                if (now.difference(last).inMilliseconds > 150) {
                  last = now;
                  notifyListeners();
                }
              },
            );
            t.done = t.total;
          } catch (e) {
            t.error = '$e';
          }
          t.finished = true;
          notifyListeners();
        }
      }
    } finally {
      _polling = false;
    }
  }

  /// Téléphone : vérifier tout de suite (bouton « Actualiser »).
  Future<void> checkNow() => _poll();
}

String formatSize(int bytes) {
  if (bytes < 1024) return '$bytes o';
  const units = ['Ko', 'Mo', 'Go'];
  var v = bytes / 1024;
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v < 10 ? 1 : 0).replaceAll('.', ',')} ${units[i]}';
}
