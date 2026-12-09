// Lecture d'un flux MJPEG (multipart/x-mixed-replace) envoyé par l'agent.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Découpe le flux en images JPEG.
class MjpegParser {
  Uint8List _buf = Uint8List(0);
  int? _pending; // taille de l'image en cours

  List<Uint8List> add(List<int> chunk) {
    final merged = Uint8List(_buf.length + chunk.length)
      ..setAll(0, _buf)
      ..setAll(_buf.length, chunk);
    _buf = merged;
    final out = <Uint8List>[];
    while (true) {
      if (_pending == null) {
        final end = _indexOf(_buf, const [13, 10, 13, 10]);
        if (end < 0) break;
        final header = latin1.decode(_buf.sublist(0, end));
        final m = RegExp(
          r'content-length:\s*(\d+)',
          caseSensitive: false,
        ).firstMatch(header);
        _buf = Uint8List.sublistView(_buf, end + 4);
        if (m == null) continue;
        _pending = int.parse(m.group(1)!);
      }
      if (_buf.length < _pending!) break;
      out.add(Uint8List.fromList(Uint8List.sublistView(_buf, 0, _pending!)));
      _buf = Uint8List.sublistView(_buf, _pending!);
      _pending = null;
    }
    return out;
  }

  static int _indexOf(Uint8List data, List<int> pattern) {
    outer:
    for (var i = 0; i <= data.length - pattern.length; i++) {
      for (var k = 0; k < pattern.length; k++) {
        if (data[i + k] != pattern[k]) continue outer;
      }
      return i;
    }
    return -1;
  }
}

/// Flux d'images ; se reconnecte tout seul si la connexion tombe.
Stream<Uint8List> mjpegFrames(Uri uri) {
  late StreamController<Uint8List> ctrl;
  HttpClient? client;
  var stopped = false;

  Future<void> run() async {
    while (!stopped) {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
      try {
        final req = await client!.getUrl(uri);
        final res = await req.close();
        if (res.statusCode != 200) {
          throw HttpException('HTTP ${res.statusCode}');
        }
        final parser = MjpegParser();
        await for (final chunk in res) {
          if (stopped) break;
          for (final f in parser.add(chunk)) {
            ctrl.add(f);
          }
        }
      } catch (e) {
        if (!stopped) ctrl.addError(e);
      } finally {
        client?.close(force: true);
      }
      if (!stopped) await Future.delayed(const Duration(seconds: 2));
    }
  }

  ctrl = StreamController<Uint8List>(
    onListen: run,
    onCancel: () {
      stopped = true;
      client?.close(force: true);
    },
  );
  return ctrl.stream;
}
