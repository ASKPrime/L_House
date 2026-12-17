// Pont entre la web app de l'iPhone et l'app L House du PC ou du Mac.
//
// L'app (toujours ouverte en arrière-plan) écoute sur 127.0.0.1:47801 ;
// l'agent de l'ordinateur (port 47800, déjà ouvert sur le réseau de la
// maison et Tailscale) vérifie le code puis transmet ici /app et /api/…
// La web app a donc exactement la même maison que l'app : pièces, TV,
// lumières, scènes et modes, pilotés par le même code.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

import 'local_agent.dart';
import 'models.dart';
import 'net/agent_client.dart';
import 'net/android_tv.dart';
import 'store.dart';
import 'ui/common.dart' show isActive, statusText, kindColor, lightColor;
import 'web_home_html.dart';

const kBridgePort = 47801;

class WebBridge {
  final HomeStore s;
  WebBridge(this.s);

  HttpServer? _server;
  final _pairings = <String, AndroidTvPairing>{};
  var _lastRefresh = DateTime(0);

  static Future<void> start(HomeStore s) async {
    if (!Platform.isWindows && !Platform.isMacOS) return;
    final b = WebBridge(s);
    try {
      b._server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        kBridgePort,
      );
    } catch (_) {
      return; // une autre instance l'a déjà
    }
    b._server!.listen((req) {
      b._handle(req).catchError((Object e) async {
        try {
          req.response.statusCode = 500;
          req.response.write(jsonEncode({'error': '$e'}));
          await req.response.close();
        } catch (_) {}
      });
    });
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    final path = req.uri.pathSegments;
    void json(Object body, [int status = 200]) {
      res.statusCode = status;
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode(body));
    }

    // Seul l'agent de cet ordinateur (même machine) peut appeler le pont.
    if (req.connectionInfo?.remoteAddress.isLoopback != true) {
      json({'error': 'Refusé'}, 403);
      await res.close();
      return;
    }

    if (req.method == 'GET' && (path.isEmpty || path.first == 'app')) {
      await _static(req, path);
      return;
    }

    final body = req.method == 'POST' && !_isAgentProxy(path)
        ? await utf8.decoder.bind(req).join()
        : '';
    final j = body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(body) as Map<String, dynamic>;

    Device dev(String id) =>
        s.device(id) ?? (throw _BridgeError('Appareil inconnu', 404));

    try {
      switch ((req.method, path)) {
        case ('GET', ['api', 'state']):
          // L'app est souvent en arrière-plan : la web app ouverte, on
          // rafraîchit l'état au plus toutes les 10 secondes.
          final now = DateTime.now();
          if (now.difference(_lastRefresh).inSeconds >= 10) {
            _lastRefresh = now;
            unawaited(s.refreshAll().catchError((_) {}));
          }
          json(_state());
        case ('POST', ['api', 'refresh']):
          await s.refreshAll().timeout(
            const Duration(seconds: 8),
            onTimeout: () {},
          );
          json(_state());
        case ('POST', ['api', 'profile']):
          await s.selectProfile(j['id'] as String?);
          json(_state());

        // Lumières
        case ('POST', ['api', 'light', final id]):
          final rgb = j['rgb'] as List?;
          await s.setLight(
            dev(id),
            on: j['on'] as bool?,
            brightness: (j['brightness'] as num?)?.round(),
            rgb: rgb == null
                ? null
                : (
                    (rgb[0] as num).toInt(),
                    (rgb[1] as num).toInt(),
                    (rgb[2] as num).toInt(),
                  ),
            kelvin: (j['kelvin'] as num?)?.round(),
          );
          json({'ok': true});

        // Télévision
        case ('POST', ['api', 'tv', final id, 'connect']):
          final d = dev(id);
          if (d.ip.isEmpty) throw _BridgeError('Adresse de la TV inconnue');
          final ok = await s.connectTv(d);
          json({'ok': ok, 'needsPairing': !ok});
        case ('POST', ['api', 'tv', final id, 'power-on']):
          final ok = await s.powerOnTv(dev(id));
          json({'ok': ok, 'needsPairing': !ok});
        case ('POST', ['api', 'tv', final id, 'key']):
          await s.tvKey(dev(id), (j['key'] as num).toInt());
          json({'ok': true});
        case ('POST', ['api', 'tv', final id, 'hdmi']):
          await s.tvHdmi(dev(id), (j['n'] as num).toInt());
          json({'ok': true});
        case ('POST', ['api', 'tv', final id, 'app']):
          await s.tvApp(dev(id), j['link'] as String);
          json({'ok': true});
        case ('POST', ['api', 'tv', final id, 'pair', 'start']):
          await _pairings.remove(id)?.cancel();
          _pairings[id] = await s.startPairing(dev(id));
          json({'ok': true});
        case ('POST', ['api', 'tv', final id, 'pair', 'finish']):
          final p = _pairings.remove(id);
          if (p == null) throw _BridgeError('Relance l\'association');
          await p.finish('${j['code']}'.trim().toUpperCase());
          final d = dev(id);
          await s.markPaired(d);
          json({'ok': await s.connectTv(d)});

        // Ordinateurs
        case ('POST', ['api', 'pc', final id, 'wake']):
          await s.wake(dev(id));
          json({'ok': true});
        case ('POST', ['api', 'pc', final id, 'power']):
          await s.pcPower(dev(id), j['action'] as String);
          json({'ok': true});
        case ('POST', ['api', 'pc', final id, 'mode']):
          await s.applyPcMode(dev(id), j['mode'] as String);
          json(_state());
        case (_, ['api', 'pc', final id, 'agent', ...final rest]):
          await _proxyAgent(req, dev(id), rest);
          return;

        // Scènes
        case ('POST', ['api', 'scene', 'evening']):
          final link = j['link'] as String?;
          json({
            'problems': await s.sceneEvening(
              link == null || link.isEmpty ? null : link,
            ),
          });
        case ('POST', ['api', 'scene', 'off']):
          json({'problems': await s.sceneAllOff()});

        default:
          json({'error': 'Inconnu'}, 404);
      }
    } on _BridgeError catch (e) {
      json({'error': e.message}, e.status);
    } on TvException catch (e) {
      json({'error': e.message}, 409);
    } on AgentException catch (e) {
      json({'error': e.message}, 409);
    } on ModeException catch (e) {
      json({'error': e.message}, 409);
    } catch (e) {
      json({'error': '$e'}, 500);
    }
    await res.close();
  }

  bool _isAgentProxy(List<String> path) =>
      path.length >= 4 &&
      path[0] == 'api' &&
      path[1] == 'pc' &&
      path[3] == 'agent';

  // ── État de la maison, calculé comme dans l'app ─────────────────────

  static String _hex(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  Map<String, Object?> _state() {
    final host = hostDevice(s.devices);
    final scenePc = s
        .ofKind(DeviceKind.computer)
        .where((d) => s.hasAgent(d) && s.linkedTv(d) != null)
        .firstOrNull;
    return {
      'host': host?.id,
      'scenePc': scenePc?.id,
      'profile': s.profile == null
          ? null
          : {
              'id': s.profile!.id,
              'name': s.profile!.name,
              'color': _hex(s.profile!.color),
              'tabs': s.profile!.tabs,
            },
      'profiles': [
        for (final p in s.profiles)
          {'id': p.id, 'name': p.name, 'color': _hex(p.color)},
      ],
      'rooms': [
        for (final r in s.rooms) {'id': r.id, 'name': r.name, 'icon': r.icon},
      ],
      'devices': [for (final d in s.devices) _device(d)],
    };
  }

  Map<String, Object?> _device(Device d) {
    final online = s.status[d.id] == OnlineStatus.online;
    final active = isActive(s, d);
    var accent = kindColor(d.kind).toARGB32();
    final base = <String, Object?>{
      'id': d.id,
      'name': d.name,
      'kind': d.kind.name,
      'roomId': d.roomId,
      'model': d.model,
      'favorite': d.favorite,
      'online': online,
      'unknown': s.status[d.id] == null ||
          s.status[d.id] == OnlineStatus.unknown,
      'active': active,
      'status': statusText(s, d),
      'hasIp': d.ip.isNotEmpty,
    };
    switch (d.kind) {
      case DeviceKind.light:
        final l = s.lightState(d);
        if (active) accent = lightColor(l).toARGB32();
        base['light'] = {
          'on': l.on,
          'brightness': l.brightness,
          'rgb': [l.r, l.g, l.b],
          'kelvin': l.kelvin,
        };
      case DeviceKind.tv:
        final t = s.tvState(d);
        base['tv'] = {
          'connected': t.connected,
          'isOn': t.isOn,
          'volume': t.volume,
          'muted': t.muted,
          'app': t.app,
          'paired': d.paired,
        };
      case DeviceKind.computer:
        final agent = s.hasAgent(d);
        base['pc'] = {
          'agent': agent,
          'mac': d.model.toLowerCase().contains('mac') || d.id == 'macbook',
          'ip': agent ? d.ip : null,
          'token': agent ? d.agentToken : null,
          'mode': agent ? s.currentPcMode(d) : null,
          'locked': s.pcLocked[d.id] == true,
          'canWake': d.mac.isNotEmpty,
          'tv': s.linkedTv(d)?.id,
          'isHost': hostDevice(s.devices)?.id == d.id,
        };
    }
    base['accent'] = _hex(accent);
    return base;
  }

  // ── Agent d'un ordinateur (écrans, son, fichiers…) ──────────────────

  Future<void> _proxyAgent(HttpRequest req, Device pc, List<String> rest) async {
    final res = req.response;
    if (!s.hasAgent(pc)) {
      res.statusCode = 409;
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode({'error': 'Agent non configuré sur ${pc.name}'}));
      await res.close();
      return;
    }
    final isHost = hostDevice(s.devices)?.id == pc.id;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final out = await client.openUrl(
        req.method,
        Uri(
          scheme: 'http',
          host: isHost ? '127.0.0.1' : pc.ip,
          port: kAgentPort,
          path: '/${rest.join('/')}',
          query: req.uri.hasQuery ? req.uri.query : null,
        ),
      );
      out.headers.set('authorization', 'Bearer ${pc.agentToken}');
      final type = req.headers.contentType;
      if (type != null) out.headers.contentType = type;
      out.contentLength = req.contentLength;
      await out.addStream(req);
      final back = await out.close();
      res.statusCode = back.statusCode;
      back.headers.forEach((name, values) {
        if (const {
          'content-length',
          'transfer-encoding',
          'connection',
        }.contains(name)) {
          return;
        }
        res.headers.set(name, values.join(', '));
      });
      if (back.contentLength >= 0) res.contentLength = back.contentLength;
      await res.addStream(back);
    } on SocketException {
      res.statusCode = 502;
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode({'error': '${pc.name} ne répond pas'}));
    } finally {
      client.close();
    }
    await res.close();
  }

  // ── Page et images ───────────────────────────────────────────────────

  Future<void> _static(HttpRequest req, List<String> path) async {
    final res = req.response;
    switch (path) {
      case [] || ['app']:
        res.headers
          ..contentType = ContentType.html
          ..set('cache-control', 'no-cache');
        res.write(webHomeHtml);
      case ['app', 'apps', final name]
          when RegExp(r'^[a-z]+\.png$').hasMatch(name):
        try {
          final data = await rootBundle.load('assets/apps/$name');
          res.headers
            ..contentType = ContentType('image', 'png')
            ..set('cache-control', 'max-age=86400');
          res.add(data.buffer.asUint8List());
        } catch (_) {
          res.statusCode = 404;
        }
      default:
        // icône, manifeste : servis par l'agent
        res.statusCode = 404;
    }
    await res.close();
  }
}

class _BridgeError implements Exception {
  final String message;
  final int status;
  _BridgeError(this.message, [this.status = 409]);
}
