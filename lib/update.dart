// Mises à jour de L House : « Une nouvelle version est disponible ».
//
// Chaque compilation GitHub publie un petit fichier latest.json :
//   {"build": 152, "version": "1.0.152", "notes": "…",
//    "windows": "https://…/LHouse-Windows.exe", "android": "https://…/LHouse.apk"}
// Le numéro de build est le nombre de commits du dépôt : il est identique
// pour les versions compilées par GitHub et celles compilées sur le Mac.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Numéro de cette version (0 = version de développement : pas de mise à jour).
const kBuild = int.fromEnvironment('LH_BUILD');

/// Adresse du fichier latest.json.
const kUpdateUrl = String.fromEnvironment(
  'LH_UPDATE_URL',
  defaultValue: 'https://github.com/ASKPrime/L_House-telechargements/releases/latest/download/latest.json',
);

class UpdateInfo {
  final int build;
  final String version;
  final String notes;
  final String? windows, android;
  UpdateInfo(this.build, this.version, this.notes, this.windows, this.android);

  factory UpdateInfo.fromJson(Map<String, dynamic> j) => UpdateInfo(
    j['build'] as int,
    j['version'] as String? ?? '${j['build']}',
    j['notes'] as String? ?? '',
    j['windows'] as String?,
    j['android'] as String?,
  );
}

/// Cette plateforme sait-elle se mettre à jour toute seule ?
bool get updatesSupported =>
    Platform.isWindows || Platform.isAndroid || Platform.isMacOS;

/// Version plus récente disponible, ou null.
Future<UpdateInfo?> checkForUpdate({bool force = false}) async {
  if (!updatesSupported || (kBuild == 0 && !force)) return null;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final req = await client.getUrl(Uri.parse(kUpdateUrl));
    final res = await req.close().timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) return null;
    final body = await utf8.decodeStream(res);
    final info = UpdateInfo.fromJson(jsonDecode(body) as Map<String, dynamic>);
    if (info.build <= kBuild) return null;
    if (Platform.isWindows && info.windows == null) return null;
    if (Platform.isAndroid && info.android == null) return null;
    if (Platform.isMacOS && macSourceDir() == null) return null;
    return info;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// Télécharge [url] dans un fichier temporaire, avec la progression (0..1).
Future<File> _download(
  String url,
  String name,
  void Function(double) onProgress,
) async {
  final client = HttpClient();
  try {
    final res = await (await client.getUrl(Uri.parse(url))).close();
    if (res.statusCode != 200) {
      throw HttpException('Téléchargement impossible (${res.statusCode})');
    }
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}$name',
    );
    final sink = file.openWrite();
    final total = res.contentLength;
    var got = 0;
    await for (final chunk in res) {
      sink.add(chunk);
      got += chunk.length;
      if (total > 0) onProgress(got / total);
    }
    await sink.close();
    return file;
  } finally {
    client.close(force: true);
  }
}

const _channel = MethodChannel('lhouse/update');

/// Installe la mise à jour : l'app se ferme et se relance toute seule.
/// Sur Android, l'installateur du téléphone s'ouvre (un appui sur Installer).
Future<void> installUpdate(
  UpdateInfo info,
  void Function(double) onProgress,
) async {
  if (Platform.isWindows) {
    final f = await _download(info.windows!, 'LHouse-maj.exe', onProgress);
    // Installation silencieuse : l'installateur ferme L House, remplace les
    // fichiers puis la relance.
    await Process.start(f.path, [
      '/VERYSILENT',
      '/SUPPRESSMSGBOXES',
      '/NORESTART',
    ], mode: ProcessStartMode.detached);
    exit(0);
  }
  if (Platform.isAndroid) {
    final f = await _download(info.android!, 'LHouse-maj.apk', onProgress);
    final ok = await _channel.invokeMethod<bool>('installApk', {
      'path': f.path,
    });
    if (ok != true) {
      throw Exception(
        'Autorise L House à installer des applications, puis touche à nouveau « Mettre à jour ».',
      );
    }
    return;
  }
  if (Platform.isMacOS) {
    // Le Mac recompile l'app depuis le projet (git pull + flutter build),
    // la remplace dans Applications puis la relance.
    final dir = macSourceDir()!;
    await Process.start('/usr/bin/open', [
      '-a',
      'Terminal',
      '$dir/Installer sur le Mac.command',
    ]);
    return;
  }
}

/// Dossier du projet sur le Mac (écrit par « Installer sur le Mac.command »).
String? macSourceDir() {
  if (!Platform.isMacOS) return null;
  try {
    final f = File(
      '${Platform.environment['HOME']}/Library/Application Support/L House/source.txt',
    );
    final dir = f.readAsStringSync().trim();
    return Directory(dir).existsSync() ? dir : null;
  } catch (_) {
    return null;
  }
}
