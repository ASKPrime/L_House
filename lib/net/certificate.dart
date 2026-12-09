// Génération d'un certificat client auto-signé (RSA 2048 / SHA-256), exigé
// par le protocole Android TV Remote v2, et lecture de la clé publique du
// certificat de la TV. DER écrit à la main pour rester sans dépendance native.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

class ClientIdentity {
  final String certificatePem;
  final String privateKeyPem;
  final BigInt modulus;
  final BigInt exponent;

  ClientIdentity({
    required this.certificatePem,
    required this.privateKeyPem,
    required this.modulus,
    required this.exponent,
  });

  Map<String, String> toJson() => {
    'cert': certificatePem,
    'key': privateKeyPem,
  };

  static ClientIdentity fromJson(Map<String, dynamic> j) {
    final cert = j['cert'] as String;
    final key = rsaPublicKeyFromCertificate(pemToDer(cert));
    return ClientIdentity(
      certificatePem: cert,
      privateKeyPem: j['key'] as String,
      modulus: key.$1,
      exponent: key.$2,
    );
  }

  /// Génère une nouvelle identité. Prend ~1 s sur un téléphone.
  static ClientIdentity generate({String commonName = 'atvremote'}) {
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

    final rsaAlg = Der.seq([Der.oid('1.2.840.113549.1.1.11'), Der.nul()]);
    final name = Der.seq([
      Der.set([
        Der.seq([Der.oid('2.5.4.3'), Der.utf8(commonName)]),
      ]),
    ]);
    final now = DateTime.now().toUtc();
    final spki = Der.seq([
      Der.seq([Der.oid('1.2.840.113549.1.1.1'), Der.nul()]),
      Der.bitString(
        Der.seq([Der.integer(pub.modulus!), Der.integer(pub.publicExponent!)]),
      ),
    ]);
    final serial =
        BigInt.from(seed.nextInt(1 << 31)) << 32 |
        BigInt.from(seed.nextInt(1 << 31));
    final tbs = Der.seq([
      Der.explicit(0, Der.integer(BigInt.two)),
      Der.integer(serial),
      rsaAlg,
      name,
      Der.seq([
        Der.utcTime(now.subtract(const Duration(days: 1))),
        Der.utcTime(DateTime.utc(2049, 12, 31)),
      ]),
      name,
      spki,
    ]);
    final signer = RSASigner(SHA256Digest(), '0609608648016503040201')
      ..init(true, PrivateKeyParameter<RSAPrivateKey>(priv));
    final sig = signer.generateSignature(tbs);
    final cert = Der.seq([tbs, rsaAlg, Der.bitString(sig.bytes)]);

    final p = priv.p!, q = priv.q!, d = priv.privateExponent!;
    final pkcs1 = Der.seq([
      Der.integer(BigInt.zero),
      Der.integer(priv.modulus!),
      Der.integer(pub.publicExponent!),
      Der.integer(d),
      Der.integer(p),
      Der.integer(q),
      Der.integer(d % (p - BigInt.one)),
      Der.integer(d % (q - BigInt.one)),
      Der.integer(q.modInverse(p)),
    ]);
    return ClientIdentity(
      certificatePem: toPem('CERTIFICATE', cert),
      privateKeyPem: toPem('RSA PRIVATE KEY', pkcs1),
      modulus: pub.modulus!,
      exponent: pub.publicExponent!,
    );
  }
}

String toPem(String label, Uint8List der) {
  final b64 = base64.encode(der);
  final lines = <String>[];
  for (var i = 0; i < b64.length; i += 64) {
    lines.add(b64.substring(i, min(i + 64, b64.length)));
  }
  return '-----BEGIN $label-----\n${lines.join('\n')}\n-----END $label-----\n';
}

Uint8List pemToDer(String pem) {
  final body = pem.split('\n').where((l) => !l.startsWith('-----')).join();
  return base64.decode(body.trim());
}

/// Extrait (modulus, exposant) de la clé publique RSA d'un certificat X.509.
(BigInt, BigInt) rsaPublicKeyFromCertificate(Uint8List der) {
  final cert = DerNode.parse(der);
  final tbs = cert.children[0];
  // Avec version explicite [0], SubjectPublicKeyInfo est le 7e élément.
  final hasVersion = tbs.children[0].tag == 0xa0;
  final spki = tbs.children[hasVersion ? 6 : 5];
  final bits = spki.children[1].value; // BIT STRING
  final rsa = DerNode.parse(Uint8List.sublistView(bits, 1));
  return (rsa.children[0].asBigInt, rsa.children[1].asBigInt);
}

class Der {
  static Uint8List _len(int n) {
    if (n < 0x80) return Uint8List.fromList([n]);
    final bytes = <int>[];
    var v = n;
    while (v > 0) {
      bytes.insert(0, v & 0xff);
      v >>= 8;
    }
    return Uint8List.fromList([0x80 | bytes.length, ...bytes]);
  }

  static Uint8List tlv(int tag, List<int> value) =>
      Uint8List.fromList([tag, ..._len(value.length), ...value]);

  static Uint8List seq(List<Uint8List> items) =>
      tlv(0x30, items.expand((e) => e).toList());
  static Uint8List set(List<Uint8List> items) =>
      tlv(0x31, items.expand((e) => e).toList());
  static Uint8List nul() => Uint8List.fromList([0x05, 0x00]);
  static Uint8List utf8(String s) => tlv(0x0c, const Utf8Encoder().convert(s));
  static Uint8List explicit(int n, Uint8List inner) => tlv(0xa0 | n, inner);
  static Uint8List bitString(List<int> bytes) => tlv(0x03, [0, ...bytes]);

  static Uint8List integer(BigInt v) {
    var hex = v.toRadixString(16);
    if (hex.length.isOdd) hex = '0$hex';
    final bytes = <int>[
      for (var i = 0; i < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ];
    if (bytes.isEmpty) bytes.add(0);
    if (bytes.first & 0x80 != 0) bytes.insert(0, 0);
    return tlv(0x02, bytes);
  }

  static Uint8List oid(String dotted) {
    final parts = dotted.split('.').map(int.parse).toList();
    final out = <int>[parts[0] * 40 + parts[1]];
    for (final p in parts.skip(2)) {
      final chunk = <int>[p & 0x7f];
      var v = p >> 7;
      while (v > 0) {
        chunk.insert(0, (v & 0x7f) | 0x80);
        v >>= 7;
      }
      out.addAll(chunk);
    }
    return tlv(0x06, out);
  }

  static Uint8List utcTime(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    final s =
        '${two(t.year % 100)}${two(t.month)}${two(t.day)}${two(t.hour)}${two(t.minute)}${two(t.second)}Z';
    return tlv(0x17, ascii.encode(s));
  }
}

class DerNode {
  final int tag;
  final Uint8List value;
  DerNode(this.tag, this.value);

  static DerNode parse(Uint8List d) => _read(d, 0).$1;

  static (DerNode, int) _read(Uint8List d, int i) {
    final tag = d[i++];
    var len = d[i++];
    if (len & 0x80 != 0) {
      final n = len & 0x7f;
      len = 0;
      for (var k = 0; k < n; k++) {
        len = (len << 8) | d[i++];
      }
    }
    return (DerNode(tag, Uint8List.sublistView(d, i, i + len)), i + len);
  }

  List<DerNode> get children {
    final out = <DerNode>[];
    var i = 0;
    while (i < value.length) {
      final r = _read(value, i);
      out.add(r.$1);
      i = r.$2;
    }
    return out;
  }

  BigInt get asBigInt {
    var r = BigInt.zero;
    for (final b in value) {
      r = (r << 8) | BigInt.from(b);
    }
    return r;
  }
}
