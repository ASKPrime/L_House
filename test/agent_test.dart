import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maison/net/agent_client.dart';

void main() {
  test('client de l\'agent : écrans, résolution, code', () async {
    final displays = [
      {
        'id': 'a_1',
        'name': 'ASUS VG27',
        'active': true,
        'primary': true,
        'connection': 'DisplayPort',
        'width': 2560,
        'height': 1440,
        'hz': 165,
        'modes': [
          {'width': 2560, 'height': 1440, 'hz': 165},
          {'width': 1920, 'height': 1080, 'hz': 60},
        ],
      },
      {
        'id': 'a_2',
        'name': 'TCL TV',
        'active': false,
        'primary': false,
        'connection': 'HDMI',
        'modes': [],
      },
    ];
    final calls = <String>[];
    final server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      kAgentPort,
    );
    server.listen((req) async {
      final res = req.response;
      if (req.headers.value('authorization') != 'Bearer ABCD2345') {
        res.statusCode = 401;
        res.write('{"error":"Code incorrect"}');
        await res.close();
        return;
      }
      final body = await utf8.decoder.bind(req).join();
      calls.add('${req.method} ${req.uri.path} $body');
      if (req.uri.path == '/displays') {
        res.write(jsonEncode(displays));
      } else if (req.uri.path.endsWith('/enable')) {
        displays[1]['active'] = true;
        res.write('{"ok":true}');
      } else {
        res.write('{"ok":true}');
      }
      await res.close();
    });

    final client = AgentClient('127.0.0.1', 'ABCD2345');
    final list = await client.displays();
    expect(list.length, 2);
    expect(list.first.resolution, '2560 × 1440 · 165 Hz');
    expect(list.first.modes[1], (1920, 1080, 60));
    expect(list[1].active, isFalse);
    await client.setDisplay('a_2', true);
    expect((await client.displays())[1].active, isTrue);
    await client.setMode('a_1', 1920, 1080, 60);
    expect(
      calls,
      contains('POST /displays/a_1/mode {"width":1920,"height":1080,"hz":60}'),
    );

    await expectLater(
      AgentClient('127.0.0.1', 'FAUX').displays(),
      throwsA(isA<AgentException>()),
    );
    await server.close(force: true);
  });
}
