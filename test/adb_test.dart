import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maison/net/adb.dart';

void main() {
  test('clé ADB : signature et clé publique au format Android', () {
    final k = AdbKey.generate();
    final token = Uint8List.fromList(List.generate(20, (i) => i * 7));
    final sig = k.sign(token);
    expect(sig.length, 256);
    // Vérification : sig^e mod n redonne le bloc PKCS#1 qui finit par le jeton.
    var s = BigInt.zero;
    for (final b in sig) {
      s = (s << 8) | BigInt.from(b);
    }
    final m = s.modPow(k.e, k.n);
    final hex = m.toRadixString(16);
    expect(hex.startsWith('1ffff'), isTrue);
    expect(
      hex.endsWith(token.map((b) => b.toRadixString(16).padLeft(2, '0')).join()),
      isTrue,
    );
    // Clé publique : 524 octets, n0inv * n[0] = -1 mod 2^32.
    final text = utf8.decode(k.publicKey());
    final raw = base64.decode(text.split(' ').first);
    expect(raw.length, 524);
    final bd = ByteData.sublistView(raw);
    final n0 = bd.getUint32(8, Endian.little);
    final inv = bd.getUint32(4, Endian.little);
    expect((n0 * inv) & 0xffffffff, 0xffffffff);
    expect(AdbKey.fromJson(k.toJson()).n, k.n);
  });
}
