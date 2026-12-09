// Agent Maison pour Windows : petit serveur HTTP local (port 47800) qui
// permet à l'application de gérer les écrans et l'alimentation du PC.
// Protégé par un code secret, à recopier dans l'application.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:maison_agent/displays.dart';

const port = 47800;
const version = '0.1.0';

Future<void> main(List<String> args) async {
  if (!Platform.isWindows) {
    stderr.writeln('L\'agent Maison fonctionne uniquement sous Windows.');
    exit(1);
  }
  if (args.contains('--install')) return install();
  if (args.contains('--uninstall')) return uninstall();

  final token = await loadToken();
  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  stdout.writeln('Agent Maison $version prêt sur le port $port.');
  stdout.writeln('Code à saisir dans l\'application : $token');

  await for (final req in server) {
    handle(req, token).catchError((Object e) {
      try {
        req.response.statusCode = 500;
        req.response.write(jsonEncode({'error': '$e'}));
        req.response.close();
      } catch (_) {}
    });
  }
}

File get configFile {
  final dir = Directory('${Platform.environment['APPDATA'] ?? '.'}\\Maison')..createSync(recursive: true);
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

Future<void> handle(HttpRequest req, String token) async {
  final res = req.response;
  res.headers.contentType = ContentType.json;
  void send(Object body, [int status = 200]) {
    res.statusCode = status;
    res.write(jsonEncode(body));
  }

  final auth = req.headers.value('authorization') ?? '';
  final path = req.uri.pathSegments;
  if (path.isEmpty || path.first != 'ping') {
    if (auth != 'Bearer $token') {
      send({'error': 'Code incorrect'}, 401);
      await res.close();
      return;
    }
  }
  final body = req.method == 'POST' ? await utf8.decoder.bind(req).join() : '';
  final json = body.isEmpty ? <String, dynamic>{} : jsonDecode(body) as Map<String, dynamic>;

  try {
    switch ((req.method, path)) {
      case ('GET', ['ping']):
        send({'app': 'maison-agent', 'version': version});
      case ('GET', ['status']):
        send({'hostname': Platform.localHostname, 'os': Platform.operatingSystemVersion, 'version': version});
      case ('GET', ['displays']):
        send(listDisplays().map((d) => d.toJson()).toList());
      case ('POST', ['displays', final id, 'enable']):
        setDisplayActive(id, true);
        send({'ok': true});
      case ('POST', ['displays', final id, 'disable']):
        setDisplayActive(id, false);
        send({'ok': true});
      case ('POST', ['displays', final id, 'mode']):
        setResolution(id, json['width'] as int, json['height'] as int, (json['hz'] as int?) ?? 0);
        send({'ok': true});
      case ('POST', ['power', final action]):
        send({'ok': true});
        await res.close();
        await Future.delayed(const Duration(milliseconds: 300));
        await power(action);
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
      await Process.run('rundll32.exe', ['powrprof.dll,SetSuspendState', '0,1,0']);
    case 'lock':
      await Process.run('rundll32.exe', ['user32.dll,LockWorkStation']);
  }
}

/// Démarrage automatique à l'ouverture de session + règle de pare-feu.
/// À lancer une fois en administrateur : maison_agent.exe --install
Future<void> install() async {
  final exe = Platform.resolvedExecutable;
  final task = await Process.run('schtasks', [
    '/create', '/f', '/sc', 'onlogon', '/rl', 'highest', '/tn', 'MaisonAgent',
    '/tr', 'powershell.exe -WindowStyle Hidden -Command "& \'$exe\'"',
  ]);
  stdout.writeln(task.exitCode == 0 ? 'Démarrage automatique activé.' : 'Échec tâche planifiée : ${task.stderr}');
  final fw = await Process.run('netsh', [
    'advfirewall', 'firewall', 'add', 'rule', 'name=Maison Agent', 'dir=in', 'action=allow',
    'protocol=TCP', 'localport=$port', 'profile=private',
  ]);
  stdout.writeln(fw.exitCode == 0 ? 'Pare-feu ouvert sur le réseau privé.' : 'Échec pare-feu : ${fw.stdout}');
  stdout.writeln('Code à saisir dans l\'application : ${await loadToken()}');
  await Process.start('schtasks', ['/run', '/tn', 'MaisonAgent']);
}

Future<void> uninstall() async {
  await Process.run('schtasks', ['/delete', '/f', '/tn', 'MaisonAgent']);
  await Process.run('netsh', ['advfirewall', 'firewall', 'delete', 'rule', 'name=Maison Agent']);
  stdout.writeln('Agent désinstallé.');
}
