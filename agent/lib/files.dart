// Partage de fichiers entre les appareils de la maison (façon LocalSend).
//
// - Un ordinateur reçoit directement : le fichier arrive dans son dossier
//   Téléchargements.
// - Un téléphone n'a pas d'agent : l'ordinateur garde le fichier dans une
//   boîte d'envoi, et l'app du téléphone vient le chercher dès qu'elle est
//   ouverte, puis le range dans ses Téléchargements.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'server.dart' show configFile;

/// Dossier de configuration de l'agent (là où se trouve agent.json).
final Directory filesConfigDir = configFile.parent;

String get _sep => Platform.pathSeparator;

String? _downloads;

/// Dossier Téléchargements de l'utilisateur (déplacé ou non sous Windows).
String downloadsDir() {
  if (_downloads != null) return _downloads!;
  String? dir;
  if (Platform.isWindows) {
    try {
      final r = Process.runSync('reg', [
        'query',
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders',
        '/v',
        '{374DE290-123F-4565-9164-39C4925E467B}',
      ]);
      final m = RegExp(
        r'REG_(?:EXPAND_)?SZ\s+(.+)$',
        multiLine: true,
      ).firstMatch('${r.stdout}');
      if (m != null) {
        dir = m.group(1)!.trim().replaceAllMapped(
          RegExp(r'%([^%]+)%'),
          (v) => Platform.environment[v.group(1)!] ?? v.group(0)!,
        );
      }
    } catch (_) {}
    dir ??= '${Platform.environment['USERPROFILE']}\\Downloads';
  } else {
    dir = '${Platform.environment['HOME']}/Downloads';
  }
  Directory(dir).createSync(recursive: true);
  return _downloads = dir;
}

/// Nom de fichier sans chemin ni caractère interdit.
String safeName(String name) {
  var n = name.split(RegExp(r'[\\/]')).last;
  n = n.replaceAll(RegExp(r'[<>:"|?*\x00-\x1f]'), '_').trim();
  n = n.replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
  if (n.isEmpty) n = 'fichier';
  if (n.length > 180) {
    final dot = n.lastIndexOf('.');
    final ext = dot > 0 && n.length - dot <= 12 ? n.substring(dot) : '';
    n = n.substring(0, 180 - ext.length) + ext;
  }
  return n;
}

/// « photo.jpg » existe déjà : « photo (1).jpg », « photo (2).jpg »…
File uniqueFile(String dir, String name) {
  var f = File('$dir$_sep$name');
  if (!f.existsSync()) return f;
  final dot = name.lastIndexOf('.');
  final base = dot > 0 ? name.substring(0, dot) : name;
  final ext = dot > 0 ? name.substring(dot) : '';
  for (var i = 1; ; i++) {
    f = File('$dir$_sep$base ($i)$ext');
    if (!f.existsSync()) return f;
  }
}

/// Écrit le corps de la requête dans [dest] (via un .part, renommé à la fin).
Future<int> _receiveTo(HttpRequest req, File dest) async {
  final part = File('${dest.path}.part');
  final sink = part.openWrite();
  var size = 0;
  try {
    await for (final chunk in req) {
      size += chunk.length;
      sink.add(chunk);
    }
    await sink.close();
  } catch (_) {
    await sink.close().catchError((_) {});
    if (part.existsSync()) part.deleteSync();
    rethrow;
  }
  final expected = req.contentLength;
  if (expected >= 0 && expected != size) {
    part.deleteSync();
    throw const FileSystemException('Envoi interrompu');
  }
  await part.rename(dest.path);
  return size;
}

final _random = Random.secure();
String _newId() =>
    List.generate(16, (_) => _random.nextInt(36).toRadixString(36)).join();

final _idPattern = RegExp(r'^[A-Za-z0-9_-]{4,64}$');

/// Derniers fichiers reçus par cet ordinateur (affichés dans l'onglet Partage).
final _received = <Map<String, Object?>>[];

// Téléphones qui sont venus chercher leurs fichiers : id → nom, vu le.
Map<String, Map<String, Object?>>? _phones;

File get _phonesFile => File('${filesConfigDir.path}${_sep}phones.json');

Map<String, Map<String, Object?>> get _phoneList {
  if (_phones != null) return _phones!;
  try {
    _phones = {
      for (final e in (jsonDecode(_phonesFile.readAsStringSync()) as Map)
          .entries)
        '${e.key}': Map<String, Object?>.from(e.value as Map),
    };
  } catch (_) {
    _phones = {};
  }
  return _phones!;
}

DateTime? _phonesSaved;

void _seePhone(String id, String name) {
  final now = DateTime.now();
  final known = _phoneList[id];
  _phoneList[id] = {
    'name': name.isEmpty ? (known?['name'] ?? 'Téléphone') : name,
    'seen': now.toIso8601String(),
  };
  // Sauvegarde au plus une fois par minute (le téléphone passe souvent).
  if (known == null ||
      _phonesSaved == null ||
      now.difference(_phonesSaved!).inMinutes >= 1) {
    _phonesSaved = now;
    try {
      _phonesFile.writeAsStringSync(jsonEncode(_phoneList));
    } catch (_) {}
  }
}

Directory _outbox(String phone) =>
    Directory('${filesConfigDir.path}${_sep}outbox$_sep$phone');

/// Fichiers en attente pour ce téléphone (supprimés après 2 jours).
List<(String, File)> _pending(String phone) {
  final dir = _outbox(phone);
  if (!dir.existsSync()) return const [];
  final list = <(String, File)>[];
  for (final d in dir.listSync().whereType<Directory>()) {
    final id = d.uri.pathSegments.where((s) => s.isNotEmpty).last;
    final files = d.listSync().whereType<File>().where(
      (f) => !f.path.endsWith('.part'),
    );
    final f = files.firstOrNull;
    if (f == null ||
        DateTime.now().difference(f.lastModifiedSync()).inDays >= 2) {
      try {
        d.deleteSync(recursive: true);
      } catch (_) {}
      continue;
    }
    list.add((id, f));
  }
  return list;
}

String _fileName(File f) => f.uri.pathSegments.last;

/// Routes /files/… (appelées une fois le code vérifié).
Future<void> handleFiles(HttpRequest req, List<String> path) async {
  final res = req.response;
  final q = req.uri.queryParameters;
  res.headers.contentType = ContentType.json;
  void send(Object body, [int status = 200]) {
    res.statusCode = status;
    res.write(jsonEncode(body));
  }

  String? phoneId() {
    final p = q['phone'] ?? '';
    return _idPattern.hasMatch(p) ? p : null;
  }

  try {
    switch ((req.method, path)) {
      // Fichier pour cet ordinateur : dans Téléchargements.
      case ('POST', ['files']):
        final dest = uniqueFile(downloadsDir(), safeName(q['name'] ?? ''));
        final size = await _receiveTo(req, dest);
        _received.insert(0, {
          'name': _fileName(dest),
          'path': dest.path,
          'size': size,
          'from': q['from'] ?? '',
          'at': DateTime.now().toIso8601String(),
        });
        if (_received.length > 30) _received.removeLast();
        send({'ok': true, 'name': _fileName(dest)});
      case ('GET', ['files', 'received']):
        send({'dir': downloadsDir(), 'files': _received});
      case ('GET', ['files', 'phones']):
        send([
          for (final e in _phoneList.entries)
            {'id': e.key, ...e.value, 'pending': _pending(e.key).length},
        ]);
      // Fichier pour un téléphone : gardé jusqu'à ce qu'il vienne le chercher.
      case ('POST', ['files', 'outbox']):
        final phone = phoneId();
        if (phone == null) {
          await req.drain<void>();
          send({'error': 'Téléphone inconnu'}, 400);
          break;
        }
        final dir = Directory('${_outbox(phone).path}$_sep${_newId()}')
          ..createSync(recursive: true);
        try {
          await _receiveTo(
            req,
            File('${dir.path}$_sep${safeName(q['name'] ?? '')}'),
          );
        } catch (_) {
          dir.deleteSync(recursive: true);
          rethrow;
        }
        send({'ok': true});
      case ('GET', ['files', 'inbox']):
        final phone = phoneId();
        if (phone == null) {
          send({'error': 'Téléphone inconnu'}, 400);
          break;
        }
        _seePhone(phone, q['name'] ?? '');
        send([
          for (final (id, f) in _pending(phone))
            {'id': id, 'name': _fileName(f), 'size': f.lengthSync()},
        ]);
      case ('GET', ['files', 'inbox', final id]):
        final phone = phoneId();
        final f = phone == null || !_idPattern.hasMatch(id)
            ? null
            : _pending(phone).where((p) => p.$1 == id).firstOrNull?.$2;
        if (f == null) {
          send({'error': 'Fichier introuvable'}, 404);
          break;
        }
        res.headers.contentType = ContentType.binary;
        res.contentLength = f.lengthSync();
        await res.addStream(f.openRead());
      case ('DELETE', ['files', 'inbox', final id]):
        final phone = phoneId();
        if (phone != null && _idPattern.hasMatch(id)) {
          final d = Directory('${_outbox(phone).path}$_sep$id');
          if (d.existsSync()) d.deleteSync(recursive: true);
        }
        send({'ok': true});
      default:
        send({'error': 'Inconnu'}, 404);
    }
  } on FileSystemException catch (e) {
    send({'error': 'Fichier : ${e.message}'}, 500);
  } catch (e) {
    try {
      send({'error': '$e'}, 500);
    } catch (_) {}
  }
  await res.close().catchError((_) {});
}
