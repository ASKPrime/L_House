// Client ADB minimal (débogage réseau, port 5555) pour voir l'image de la
// Google TV : « screencap » une fois par seconde environ.
// La TV demande une seule fois d'autoriser L House (« Toujours autoriser »).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

const kAdbPort = 5555;

const _cnxn = 0x4e584e43, _auth = 0x48545541, _open = 0x4e45504f;
const _okay = 0x59414b4f, _clse = 0x45534c43, _wrte = 0x45545257;

/// Clé RSA de L House pour ADB (gardée dans les préférences).
class AdbKey {
  final BigInt n, e, d;
  AdbKey(this.n, this.e, this.d);

  Map<String, String> toJson() => {
    'n': n.toRadixString(16),
    'e': e.toRadixString(16),
    'd': d.toRadixString(16),
  };

  static AdbKey fromJson(Map<String, dynamic> j) => AdbKey(
    BigInt.parse(j['n'], radix: 16),
    BigInt.parse(j['e'], radix: 16),
    BigInt.parse(j['d'], radix: 16),
  );

  static AdbKey generate() {
    final rnd = FortunaRandom();
    final seed = Random.secure();
    rnd.seed(
      KeyParameter(
        Uint8List.fromList(List.generate(32, (_) => seed.nextInt(256))),
      ),
    );
    final gen = RSAKeyGenerator()
      ..init(
        ParametersWithRandom(
          RSAKeyGeneratorParameters(BigInt.from(65537), 2048, 64),
          rnd,
        ),
      );
    final pair = gen.generateKeyPair();
    final pub = pair.publicKey;
    final priv = pair.privateKey;
    return AdbKey(pub.modulus!, pub.exponent!, priv.privateExponent!);
  }

  /// Signature PKCS#1 v1.5 (SHA-1) du jeton envoyé par la TV.
  Uint8List sign(Uint8List token) {
    const prefix = [
      0x30, 0x21, 0x30, 0x09, 0x06, 0x05, 0x2b, 0x0e, //
      0x03, 0x02, 0x1a, 0x05, 0x00, 0x04, 0x14,
    ];
    final t = [...prefix, ...token];
    const k = 256;
    final em = Uint8List(k)
      ..[0] = 0
      ..[1] = 1;
    final ps = k - 3 - t.length;
    for (var i = 0; i < ps; i++) {
      em[2 + i] = 0xff;
    }
    em[2 + ps] = 0;
    em.setRange(3 + ps, k, t);
    final m = _toBig(em);
    final s = m.modPow(d, n);
    return _fromBig(s, k);
  }

  /// Clé publique au format Android (base64 + nom).
  Uint8List publicKey() {
    final r = BigInt.one << 2048;
    final rr = (r * r) % n;
    final n0 = (n % (BigInt.one << 32)).toInt();
    // n0inv = -1 / n[0] mod 2^32
    var inv = 1;
    for (var i = 0; i < 5; i++) {
      inv = (inv * (2 - n0 * inv)) & 0xffffffff;
    }
    final n0inv = (-inv) & 0xffffffff;
    final b = ByteData(4 + 4 + 256 + 256 + 4);
    b.setUint32(0, 64, Endian.little);
    b.setUint32(4, n0inv, Endian.little);
    final nb = _fromBig(n, 256).reversed.toList();
    final rb = _fromBig(rr, 256).reversed.toList();
    for (var i = 0; i < 256; i++) {
      b.setUint8(8 + i, nb[i]);
      b.setUint8(264 + i, rb[i]);
    }
    b.setUint32(520, e.toInt(), Endian.little);
    final text = '${base64.encode(b.buffer.asUint8List())} L-House\u0000';
    return Uint8List.fromList(utf8.encode(text));
  }
}

BigInt _toBig(List<int> bytes) {
  var r = BigInt.zero;
  for (final x in bytes) {
    r = (r << 8) | BigInt.from(x);
  }
  return r;
}

Uint8List _fromBig(BigInt v, int len) {
  final out = Uint8List(len);
  var x = v;
  for (var i = len - 1; i >= 0; i--) {
    out[i] = (x & BigInt.from(0xff)).toInt();
    x >>= 8;
  }
  return out;
}

class AdbException implements Exception {
  final String message;
  AdbException(this.message);
  @override
  String toString() => message;
}

class _Packet {
  final int cmd, arg0, arg1;
  final Uint8List data;
  _Packet(this.cmd, this.arg0, this.arg1, this.data);
}

/// Connexion ADB à la TV.
class AdbConnection {
  final String host;
  final AdbKey key;
  Socket? _socket;
  final _buf = BytesBuilder(copy: false);
  final _packets = StreamController<_Packet>.broadcast();
  int _nextId = 1;
  bool _ready = false;

  /// Vrai pendant que la TV attend « Autoriser » à l'écran.
  bool waitingApproval = false;

  AdbConnection(this.host, this.key);

  bool get isConnected => _ready && _socket != null;

  void _send(int cmd, int a0, int a1, [List<int> data = const []]) {
    final h = ByteData(24);
    var sum = 0;
    for (final x in data) {
      sum += x;
    }
    h.setUint32(0, cmd, Endian.little);
    h.setUint32(4, a0, Endian.little);
    h.setUint32(8, a1, Endian.little);
    h.setUint32(12, data.length, Endian.little);
    h.setUint32(16, sum & 0xffffffff, Endian.little);
    h.setUint32(20, cmd ^ 0xffffffff, Endian.little);
    _socket!.add(h.buffer.asUint8List());
    if (data.isNotEmpty) _socket!.add(data);
  }

  void _onData(Uint8List chunk) {
    _buf.add(chunk);
    var all = _buf.takeBytes();
    while (all.length >= 24) {
      final h = ByteData.sublistView(all, 0, 24);
      final len = h.getUint32(12, Endian.little);
      if (all.length < 24 + len) break;
      _packets.add(
        _Packet(
          h.getUint32(0, Endian.little),
          h.getUint32(4, Endian.little),
          h.getUint32(8, Endian.little),
          Uint8List.fromList(all.sublist(24, 24 + len)),
        ),
      );
      all = Uint8List.sublistView(all, 24 + len);
    }
    _buf.add(all);
  }

  Future<void> connect({
    Duration approval = const Duration(seconds: 40),
  }) async {
    if (isConnected) return;
    final s = await Socket.connect(
      host,
      kAdbPort,
      timeout: const Duration(seconds: 3),
    );
    _socket = s;
    s.listen(
      _onData,
      onDone: close,
      onError: (_) => close(),
      cancelOnError: true,
    );
    final it = StreamIterator(_packets.stream);
    _send(_cnxn, 0x01000000, 256 * 1024, utf8.encode('host::\u0000'));
    var signed = false;
    final deadline = DateTime.now().add(approval);
    try {
      while (true) {
        final left = deadline.difference(DateTime.now());
        if (left.isNegative) {
          throw AdbException('Autorisation refusée sur la TV');
        }
        if (!await it.moveNext().timeout(left)) {
          throw AdbException('La TV a fermé la connexion');
        }
        final p = it.current;
        if (p.cmd == _cnxn) {
          _ready = true;
          waitingApproval = false;
          return;
        }
        if (p.cmd == _auth && p.arg0 == 1) {
          if (!signed) {
            signed = true;
            _send(_auth, 2, 0, key.sign(p.data));
          } else {
            // Clé inconnue de la TV : elle affiche « Autoriser le débogage ? ».
            waitingApproval = true;
            _send(_auth, 3, 0, key.publicKey());
          }
        }
      }
    } on TimeoutException {
      throw AdbException('Autorise L House sur la TV (« Toujours autoriser »)');
    } finally {
      await it.cancel();
    }
  }

  /// Exécute [command] et renvoie sa sortie brute.
  Future<Uint8List> exec(String command) async {
    if (!isConnected) throw AdbException('TV non connectée');
    final local = _nextId++;
    final out = BytesBuilder(copy: false);
    final done = Completer<Uint8List>();
    int? remote;
    late StreamSubscription<_Packet> sub;
    sub = _packets.stream.listen((p) {
      if (p.arg1 != local) return;
      if (p.cmd == _okay) {
        remote = p.arg0;
      } else if (p.cmd == _wrte) {
        out.add(p.data);
        _send(_okay, local, p.arg0);
      } else if (p.cmd == _clse) {
        if (remote != null) _send(_clse, local, remote!);
        if (!done.isCompleted) done.complete(out.takeBytes());
      }
    });
    _send(_open, local, 0, utf8.encode('exec:$command\u0000'));
    try {
      return await done.future.timeout(const Duration(seconds: 8));
    } finally {
      await sub.cancel();
    }
  }

  /// Capture de l'écran de la TV (PNG).
  Future<Uint8List> screenshot() => exec('screencap -p');

  void close() {
    _ready = false;
    _socket?.destroy();
    _socket = null;
  }
}
