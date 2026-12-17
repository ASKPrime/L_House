// Serveur de l'agent L House (Windows et macOS), utilisé par l'exécutable
// MaisonAgent.exe et directement par l'app L House sur Mac.
// Agent L House pour Windows et macOS : petit serveur HTTP local (port 47800)
// qui permet à l'application de gérer les écrans et l'alimentation.
// Protégé par un code secret, à recopier dans l'application.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'audio_mac.dart';
import 'audio_win.dart';
import 'capture.dart';
import 'capture_mac.dart';
import 'displays.dart';
import 'files.dart';
import 'input.dart' as input;
import 'mac.dart';
import 'web.dart';

const port = 47800;
const version = '0.4.0';
final isMac = Platform.isMacOS;

File get configFile {
  if (isMac) {
    final dir = Directory(
      '${Platform.environment['HOME']}/Library/Application Support/L House',
    )..createSync(recursive: true);
    return File('${dir.path}/agent.json');
  }
  final dir = Directory('${Platform.environment['APPDATA'] ?? '.'}\\Maison')
    ..createSync(recursive: true);
  return File('${dir.path}\\agent.json');
}

Future<String> loadToken() async {
  final f = configFile;
  if (f.existsSync()) {
    try {
      return (jsonDecode(f.readAsStringSync()) as Map)['token'] as String;
    } catch (_) {}
  }
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  final token = List.generate(8, (_) => chars[r.nextInt(chars.length)]).join();
  f.writeAsStringSync(jsonEncode({'token': token}));
  return token;
}

final _failures = <String, int>{};
final _blockedUntil = <String, DateTime>{};

/// Adresses privées (box), Tailscale (100.64.0.0/10) et la machine elle-même.
bool _isPrivate(InternetAddress a) {
  if (a.isLoopback || a.isLinkLocal) return true;
  final b = a.rawAddress;
  if (a.type == InternetAddressType.IPv4) {
    return b[0] == 10 ||
        (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
        (b[0] == 192 && b[1] == 168) ||
        (b[0] == 100 && b[1] >= 64 && b[1] <= 127);
  }
  // IPv6 : adresses locales uniques (fc00::/7, dont Tailscale fd7a:…).
  return (b[0] & 0xfe) == 0xfc;
}

Future<void> handle(HttpRequest req, String token) async {
  final res = req.response;
  res.headers.contentType = ContentType.json;
  void send(Object body, [int status = 200]) {
    res.statusCode = status;
    res.write(jsonEncode(body));
  }

  // Réseau de la maison et Tailscale seulement : refusé depuis Internet,
  // même si un port était ouvert par erreur sur la box.
  final from = req.connectionInfo?.remoteAddress;
  if (from == null || !_isPrivate(from)) {
    send({'error': 'Réseau non autorisé'}, 403);
    await res.close();
    return;
  }
  // Web app pour l'iPhone : la page elle-même ne demande pas de code.
  final segments = req.uri.pathSegments;
  // Elle vient de l'app L House de cet ordinateur (mêmes écrans que
  // l'app) ; sinon, version simple intégrée à l'agent.
  if (req.method == 'GET' &&
      (segments.isEmpty || segments.first == 'app')) {
    final own = segments.length == 2 &&
        (segments[1] == 'icon.png' || segments[1] == 'manifest.json');
    if (own || !await proxyToApp(req)) await serveWebApp(req, segments);
    return;
  }
  final auth =
      req.headers.value('authorization') ??
      'Bearer ${req.uri.queryParameters['token'] ?? ''}';
  final path = req.uri.pathSegments;
  if (path.isEmpty || path.first != 'ping') {
    // Trop d'essais de code faux : cette adresse attend 10 minutes.
    final ip = from.address;
    final blocked = _blockedUntil[ip];
    if (blocked != null && DateTime.now().isBefore(blocked)) {
      send({'error': 'Trop d\'essais, réessaie plus tard'}, 429);
      await res.close();
      return;
    }
    if (auth != 'Bearer $token') {
      final n = (_failures[ip] ?? 0) + 1;
      _failures[ip] = n;
      if (n >= 10) {
        _failures.remove(ip);
        _blockedUntil[ip] = DateTime.now().add(const Duration(minutes: 10));
      }
      send({'error': 'Code incorrect'}, 401);
      await res.close();
      return;
    }
    _failures.remove(ip);
  }
  // Web app : maison, TV, lumières… gérées par l'app de cet ordinateur.
  if (path.isNotEmpty && path.first == 'api') {
    if (!await proxyToApp(req)) {
      send({'error': 'Ouvre L House sur cet ordinateur'}, 503);
      await res.close();
    }
    return;
  }
  // Fichiers : le corps est le fichier lui-même, lu en flux.
  if (path.isNotEmpty && path.first == 'files') {
    await handleFiles(req, path);
    return;
  }
  final body = req.method == 'POST' ? await utf8.decoder.bind(req).join() : '';
  final json = body.isEmpty
      ? <String, dynamic>{}
      : jsonDecode(body) as Map<String, dynamic>;

  try {
    switch ((req.method, path)) {
      case ('GET', ['ping']):
        send({
          'app': 'maison-agent',
          'version': version,
          'hostname': Platform.localHostname,
        });
      case ('GET', ['status']):
        send({
          'hostname': Platform.localHostname,
          'os': Platform.operatingSystemVersion,
          'version': version,
          'locked': isMac ? macLocked() : input.winLocked(),
          'screenOff': isMac && macScreenAsleep(),
          if (isMac) 'canControl': macCanControl(),
          if (isMac) 'canCapture': macCanCapture(),
          'diag': agentDiagnostics(),
        });
      case ('GET', ['displays']):
        send(
          isMac
              ? macDisplaysJson()
              : listDisplays().map((d) => d.toJson()).toList(),
        );
      case ('POST', ['displays', _, 'enable' || 'disable']) when isMac:
        send({'error': 'macOS ne permet pas d\'éteindre un écran'}, 409);
      case ('POST', ['displays', final id, 'enable']):
        setDisplayActive(id, true);
        send({'ok': true});
      case ('POST', ['displays', final id, 'disable']):
        setDisplayActive(id, false);
        send({'ok': true});
      case ('POST', ['displays', final id, 'clone']):
        cloneDisplay(id, json['of'] as String);
        send({'ok': true});
      case ('POST', ['displays', 'max-refresh']) when !isMac:
        final caps = <String, int>{
          for (final e in ((json['caps'] as Map?) ?? const {}).entries)
            '${e.key}': (e.value as num).toInt(),
        };
        send({'ok': true, 'changed': maxRefreshAll(caps)});
      case ('POST', ['layout', 'desk']):
        arrangeDesk(json['main'] as String, json['left'] as String);
        send({'ok': true});
      case ('POST', ['displays', final id, 'mode']) when isMac:
        macSetResolution(
          id,
          json['width'] as int,
          json['height'] as int,
          (json['hz'] as int?) ?? 0,
        );
        send({'ok': true});
      case ('POST', ['displays', final id, 'mode']):
        setResolution(
          id,
          json['width'] as int,
          json['height'] as int,
          (json['hz'] as int?) ?? 0,
        );
        send({'ok': true});
      case ('GET', ['displays', final id, 'stream']):
        await stream(req, id);
        return;
      // Son : sorties audio et appareils Bluetooth (AirPods, manette…)
      case ('GET', ['audio']):
        send(await (isMac ? macAudio() : winAudio()));
      case ('POST', ['audio', 'output']):
        final id = json['id'] as String;
        isMac ? macSetOutput(id) : await winSetOutput(id);
        send({'ok': true});
      case ('POST', ['bluetooth', final address, 'connect' || 'disconnect']):
        final on = path.last == 'connect';
        await (isMac ? macBluetooth(address, on) : winBluetooth(address, on));
        send({'ok': true});
      case ('GET', ['input', 'ws']):
        // Souris/clavier en continu : une seule connexion, événements dans
        // l'ordre et sans latence de requête.
        final ws = await WebSocketTransformer.upgrade(req);
        ws.listen((m) {
          try {
            handleInput(jsonDecode(m as String) as Map<String, dynamic>);
          } catch (_) {}
        });
        return;
      case ('POST', ['wol']):
        // Relais : réveille un appareil (la TV) depuis cet ordinateur.
        await sendWol(json['mac'] as String, json['ip'] as String?);
        send({'ok': true});
      case ('POST', ['input']):
        handleInput(json);
        send({'ok': true});
      case ('POST', ['power', final action]):
        send({'ok': true});
        await res.close();
        await Future.delayed(const Duration(milliseconds: 300));
        await (isMac ? macPower(action) : power(action));
        return;
      default:
        send({'error': 'Inconnu'}, 404);
    }
  } on DisplayException catch (e) {
    send({'error': e.message}, 409);
  }
  await res.close();
}

Future<void> power(String action) async {
  switch (action) {
    case 'shutdown':
      await Process.run('shutdown', ['/s', '/t', '0']);
    case 'restart':
      await Process.run('shutdown', ['/r', '/t', '0']);
    case 'sleep':
      await Process.run('rundll32.exe', [
        'powrprof.dll,SetSuspendState',
        '0,1,0',
      ]);
    case 'lock':
      await Process.run('rundll32.exe', ['user32.dll,LockWorkStation']);
  }
}

/// Démarrage automatique à l'ouverture de session + règle de pare-feu.
/// À lancer une fois en administrateur : maison_agent.exe --install
Future<void> install() async {
  final exe = Platform.resolvedExecutable;
  // Tâche sans déclencheur : c'est l'app L House qui lance l'agent à son
  // ouverture (sans fenêtre noire), et l'agent s'arrête quand elle se ferme.
  final xml = File('${Directory.systemTemp.path}\\lhouse-agent-task.xml');
  final def =
      """<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <Principals>
    <Principal id="Author">
      <LogonType>InteractiveToken</LogonType>
      <RunLevel>LeastPrivilege</RunLevel>
    </Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <AllowStartOnDemand>true</AllowStartOnDemand>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>
    <Enabled>true</Enabled>
  </Settings>
  <Actions Context="Author">
    <Exec>
      <Command>powershell.exe</Command>
      <Arguments>-NoProfile -WindowStyle Hidden -Command "&amp; '$exe'"</Arguments>
    </Exec>
  </Actions>
</Task>
""";
  // schtasks attend de l'UTF-16 avec BOM.
  final units = def.codeUnits;
  final bytes = <int>[0xFF, 0xFE];
  for (final u in units) {
    bytes
      ..add(u & 0xFF)
      ..add(u >> 8);
  }
  xml.writeAsBytesSync(bytes);
  final task = await Process.run('schtasks', [
    '/create',
    '/f',
    '/tn',
    'MaisonAgent',
    '/xml',
    xml.path,
  ]);
  try {
    xml.deleteSync();
  } catch (_) {}
  stdout.writeln(
    task.exitCode == 0
        ? 'Tâche de lancement créée.'
        : 'Échec tâche planifiée : ${task.stderr}${task.stdout}',
  );
  // Pare-feu : réseau privé ET public (le Wi-Fi de la maison est souvent
  // classé « public » par Windows).
  await Process.run('netsh', [
    'advfirewall',
    'firewall',
    'delete',
    'rule',
    'name=Maison Agent',
  ]);
  final fw = await Process.run('netsh', [
    'advfirewall',
    'firewall',
    'add',
    'rule',
    'name=Maison Agent',
    'dir=in',
    'action=allow',
    'protocol=TCP',
    'localport=$port',
    'profile=any',
  ]);
  stdout.writeln(
    fw.exitCode == 0 ? 'Pare-feu ouvert.' : 'Échec pare-feu : ${fw.stdout}',
  );
  stdout.writeln('Code à saisir dans l\'application : ${await loadToken()}');
}

Future<void> uninstall() async {
  await Process.run('schtasks', ['/delete', '/f', '/tn', 'MaisonAgent']);
  await Process.run('netsh', [
    'advfirewall',
    'firewall',
    'delete',
    'rule',
    'name=Maison Agent',
  ]);
  stdout.writeln('Agent désinstallé.');
}

// ---------- Flux vidéo ----------

final _rects = <String, (Rect, DateTime)>{};

Rect? displayRect(String id) {
  final cached = _rects[id];
  if (cached != null && DateTime.now().difference(cached.$2).inSeconds < 10) {
    return cached.$1;
  }
  if (isMac) {
    for (final d in macDisplays()) {
      _rects['${d.id}'] = (
        Rect(d.x.round(), d.y.round(), d.width.round(), d.height.round()),
        DateTime.now(),
      );
    }
    return _rects[id]?.$1;
  }
  for (final d in listDisplays(details: false)) {
    final m = d.mode;
    if (m != null) {
      _rects[d.id] = (Rect(m.x, m.y, m.width, m.height), DateTime.now());
    }
  }
  return _rects[id]?.$1;
}

/// Flux MJPEG (multipart/x-mixed-replace) : ?w=largeur&fps=images/s&q=qualité
Future<void> stream(HttpRequest req, String id) async {
  final res = req.response;
  final q = req.uri.queryParameters;
  final width = int.tryParse(q['w'] ?? '') ?? 480;
  final fps = (int.tryParse(q['fps'] ?? '') ?? 20).clamp(1, 30);
  final quality = (int.tryParse(q['q'] ?? '') ?? 65).clamp(20, 90);
  res.bufferOutput = false;
  res.headers.contentType = ContentType.parse(
    'multipart/x-mixed-replace; boundary=frame',
  );
  res.headers.set('cache-control', 'no-cache');
  var open = true;
  unawaited(res.done.then((_) => open = false, onError: (_) => open = false));
  // Un seul flux par appareil et par écran : une reconnexion remplace
  // l'ancien flux au lieu de s'y ajouter (plusieurs captures en parallèle
  // ralentissaient les jeux).
  final client = req.connectionInfo?.remoteAddress.address ?? '?';
  final key = '$client|$id';
  _streams.remove(key)?.call();
  void stop() => open = false;
  _streams[key] = stop;
  // Et jamais plus de 3 flux en tout.
  while (_streams.length > 3) {
    _streams.remove(_streams.keys.first)?.call();
  }
  _streamCountChanged(1);
  var macNative = true;

  Future<Uint8List?> grab() async {
    final rect = displayRect(id);
    if (rect == null) return null;
    if (!isMac) return _withWorker((w) => w.capture(rect, width, quality));
    // Capture native ; à défaut, l'ancienne méthode (lente).
    if (macNative) {
      try {
        return await _withWorker(
          (w) => w.captureMac(int.parse(id), width, quality),
        );
      } catch (e) {
        if ('$e'.contains('Enregistrement')) rethrow;
        macNative = false;
      }
    }
    return macCaptureJpeg(id, width, quality);
  }

  // Image suivante capturée pendant l'envoi de la précédente : la capture
  // et le réseau ne s'attendent plus, le flux est plus régulier.
  final frame = Duration(microseconds: 1000000 ~/ fps);
  var started = DateTime.now();
  // Erreur d'une capture lancée d'avance : récupérée au tour suivant, jamais
  // « non gérée » (ce qui arrêterait l'agent).
  Future<Uint8List?> ahead() => grab()..ignore();
  var next = ahead();
  while (open) {
    try {
      final jpeg = await next;
      if (jpeg == null) {
        await Future.delayed(const Duration(seconds: 1));
        started = DateTime.now();
        next = ahead();
        continue;
      }
      // Cadence : on lance la prochaine capture à l'heure prévue.
      final wait = frame - DateTime.now().difference(started);
      if (wait > Duration.zero) await Future.delayed(wait);
      started = DateTime.now();
      next = ahead();
      res.add(
        ascii.encode(
          '--frame\r\nContent-Type: image/jpeg\r\nContent-Length: ${jpeg.length}\r\n\r\n',
        ),
      );
      res.add(jpeg);
      res.add(ascii.encode('\r\n'));
      // Client parti sans fermer : on arrête la capture au lieu d'attendre.
      await res.flush().timeout(const Duration(seconds: 5));
    } catch (_) {
      break;
    }
  }
  try {
    await next.timeout(const Duration(seconds: 2));
  } catch (_) {}
  _streamCountChanged(-1);
  if (_streams[key] == stop) _streams.remove(key);
  try {
    await res.close();
  } catch (_) {}
}

/// Flux en cours : « client|écran » → arrêt.
final _streams = <String, void Function()>{};

/// Priorité normale pendant une prise en main (flux fluide), basse sinon
/// (les jeux passent avant).
var _activeStreams = 0;
Timer? _idleWorker;
void _streamCountChanged(int delta) {
  _activeStreams = max(0, _activeStreams + delta);
  if (!isMac) setProcessPriority(low: _activeStreams == 0);
  _idleWorker?.cancel();
  // Plus aucun flux depuis 30 s : l'isolate de capture est libéré.
  if (_activeStreams == 0) {
    _idleWorker = Timer(const Duration(seconds: 30), () {
      if (_activeStreams > 0) return;
      _withWorker<void>((w) async {
        _sharedWorker = null;
        w.close();
      }).catchError((_) {});
    });
  }
}

/// Un seul isolate de capture pour tout l'agent, utilisé à tour de rôle :
/// avant, chaque connexion en lançait un nouveau (et initialisait GDI+ à
/// nouveau), et ceux tués en pleine capture laissaient des ressources Windows
/// derrière eux, ce qui ralentissait le PC après plusieurs prises en main.
CaptureWorker? _sharedWorker;
Future<void> _workerQueue = Future.value();

Future<T> _withWorker<T>(Future<T> Function(CaptureWorker w) job) {
  final result = Completer<T>();
  final turn = Completer<void>();
  final previous = _workerQueue;
  _workerQueue = turn.future;
  previous.whenComplete(() async {
    try {
      final w = _sharedWorker ??= await CaptureWorker.start();
      result.complete(await job(w).timeout(const Duration(seconds: 5)));
    } on TimeoutException catch (e, st) {
      // Capture bloquée : on repart d'un isolate neuf.
      _sharedWorker?.close();
      _sharedWorker = null;
      result.completeError(e, st);
    } catch (e, st) {
      result.completeError(e, st);
    } finally {
      turn.complete();
    }
  });
  return result.future;
}

/// Diagnostic affiché dans l'app (Réglages › Ce PC) : de quoi voir ce qui
/// reste ouvert après une prise en main.
Map<String, Object> agentDiagnostics() => {
  'streams': _activeStreams,
  'worker': _sharedWorker != null,
  'memoryMb': ProcessInfo.currentRss ~/ (1024 * 1024),
  if (!isMac) 'gdiObjects': gdiObjectCount(),
};

// ---------- Souris et clavier ----------

/// {display, type: move|down|up|click|scroll|text|key, x, y (0..1), button, delta, text, vk, mods}
void handleInput(Map<String, dynamic> j) {
  final type = j['type'] as String? ?? '';
  final id = j['display'] as String?;
  if (id != null && j['x'] != null && j['y'] != null) {
    final r = displayRect(id);
    if (r != null) {
      final x =
          r.x +
          ((j['x'] as num).toDouble().clamp(0, 1) * (r.width - 1)).round();
      final y =
          r.y +
          ((j['y'] as num).toDouble().clamp(0, 1) * (r.height - 1)).round();
      if (isMac) {
        macMoveTo(
          (r.x + (j['x'] as num).toDouble().clamp(0, 1) * r.width).toDouble(),
          (r.y + (j['y'] as num).toDouble().clamp(0, 1) * r.height).toDouble(),
        );
      } else {
        input.moveTo(x, y);
      }
    }
  }
  final btn = j['button'] as String? ?? 'left';
  if (isMac) {
    switch (type) {
      case 'down':
        macButton(btn, true);
      case 'up':
        macButton(btn, false);
      case 'click':
        macClick(btn);
      case 'scroll':
        macScroll((j['delta'] as num? ?? 0).toDouble());
      case 'text':
        macTypeText(j['text'] as String? ?? '');
      case 'key':
        macPressKey(
          j['vk'] as int,
          modifiers: [
            for (final m in (j['mods'] as List? ?? const [])) m as int,
          ],
        );
    }
    return;
  }
  switch (type) {
    case 'down':
      input.button(btn, true);
    case 'up':
      input.button(btn, false);
    case 'click':
      input.click(btn);
    case 'scroll':
      input.scroll((j['delta'] as num? ?? 0).toDouble());
    case 'text':
      input.typeText(j['text'] as String? ?? '');
    case 'key':
      input.pressKey(
        j['vk'] as int,
        modifiers: [for (final m in (j['mods'] as List? ?? const [])) m as int],
      );
  }
}

// ---------- macOS : démarrage automatique ----------

const _label = 'fr.alexis.lhouse.agent';
String get _plistPath =>
    '${Platform.environment['HOME']}/Library/LaunchAgents/$_label.plist';

/// Démarre l'agent à chaque ouverture de session (LaunchAgent utilisateur).
Future<void> installMac() async {
  final exe = Platform.resolvedExecutable;
  final logs = '${configFile.parent.path}/agent.log';
  File(_plistPath)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$_label</string>
  <key>ProgramArguments</key><array><string>$exe</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$logs</string>
  <key>StandardErrorPath</key><string>$logs</string>
</dict>
</plist>
''');
  final uid = (await Process.run('/usr/bin/id', [
    '-u',
  ])).stdout.toString().trim();
  await Process.run('/bin/launchctl', ['bootout', 'gui/$uid/$_label']);
  final r = await Process.run('/bin/launchctl', [
    'bootstrap',
    'gui/$uid',
    _plistPath,
  ]);
  stdout.writeln(
    r.exitCode == 0
        ? 'Démarrage automatique activé.'
        : 'Échec du démarrage automatique : ${r.stderr}',
  );
  stdout.writeln('Code à saisir dans l\'application : ${await loadToken()}');
}

Future<void> uninstallMac() async {
  final uid = (await Process.run('/usr/bin/id', [
    '-u',
  ])).stdout.toString().trim();
  await Process.run('/bin/launchctl', ['bootout', 'gui/$uid/$_label']);
  final f = File(_plistPath);
  if (f.existsSync()) f.deleteSync();
  stdout.writeln('Agent désinstallé.');
}

/// Démarre le serveur de l'agent (dans l'app sur Mac, ou dans l'exécutable).
/// Fichier verrouillé par l'app L House tant qu'elle est ouverte (Windows).
File get appLockFile => File('${configFile.parent.path}\\app.lock');

/// Windows : l'agent s'arrête quand l'app L House n'est plus ouverte.
void exitWithApp() {
  Timer.periodic(const Duration(seconds: 3), (_) {
    RandomAccessFile? f;
    try {
      f = appLockFile.openSync(mode: FileMode.append);
      f.lockSync(FileLock.exclusive);
      // Verrou obtenu : l'app est fermée.
      f.unlockSync();
      f.closeSync();
      exit(0);
    } catch (_) {
      try {
        f?.closeSync();
      } catch (_) {}
    }
  });
}

Future<HttpServer> startAgent() async {
  if (!isMac) {
    enableDpiAwareness();
    lowerProcessPriority();
  }
  final token = await loadToken();
  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  server.listen((req) {
    handle(req, token).catchError((Object e) {
      try {
        req.response.statusCode = 500;
        req.response.write(jsonEncode({'error': '$e'}));
        req.response.close();
      } catch (_) {}
    });
  });
  return server;
}

/// Paquet magique Wake-on-LAN (broadcast + adresse du sous-réseau).
Future<void> sendWol(String mac, String? ip) async {
  final hex = mac.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
  if (hex.length != 12) throw ArgumentError('Adresse MAC invalide');
  final m = [
    for (var i = 0; i < 12; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ];
  final packet = [...List.filled(6, 0xff), for (var i = 0; i < 16; i++) ...m];
  final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0)
    ..broadcastEnabled = true;
  final targets = {'255.255.255.255'};
  if (ip != null && RegExp(r'^\d+\.\d+\.\d+\.\d+$').hasMatch(ip)) {
    final p = ip.split('.');
    targets
      ..add('${p[0]}.${p[1]}.${p[2]}.255')
      ..add(ip);
  }
  for (var r = 0; r < 3; r++) {
    for (final t in targets) {
      for (final port in [9, 7]) {
        try {
          s.send(packet, InternetAddress(t), port);
        } catch (_) {}
      }
    }
    await Future.delayed(const Duration(milliseconds: 100));
  }
  s.close();
}
