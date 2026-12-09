import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maison/net/android_tv.dart';
import 'package:maison/net/certificate.dart';
import 'package:maison/net/proto.dart';
import 'package:maison/net/wol.dart';

void main() {
  late ClientIdentity client;
  late ClientIdentity tv;

  setUpAll(() {
    client = ClientIdentity.generate();
    tv = ClientIdentity.generate(commonName: 'fake-tv');
    final dir = Directory('build/test-certs')..createSync(recursive: true);
    File('${dir.path}/client.pem').writeAsStringSync(client.certificatePem);
    File('${dir.path}/client.key').writeAsStringSync(client.privateKeyPem);
  });

  test('protobuf aller-retour', () {
    final w = ProtoWriter()
      ..int32(1, 2)
      ..int32(2, 200)
      ..message(10, ProtoWriter()..string(1, 'atvremote'));
    final m = ProtoMessage.parse(w.toBytes());
    expect(m.intOf(1), 2);
    expect(m.intOf(2), 200);
    expect(m.messageOf(10)!.stringOf(1), 'atvremote');
    final framer = DelimitedFramer();
    final bytes = [...w.toDelimited(), ...w.toDelimited()];
    expect(framer.add(bytes.sublist(0, 5)), isEmpty);
    expect(framer.add(bytes.sublist(5)).length, 2);
    expect(ProtoWriter.varint(300), [0xac, 0x02]);
  });

  test('certificat : clé publique relue depuis le DER', () {
    final key = rsaPublicKeyFromCertificate(pemToDer(client.certificatePem));
    expect(key.$1, client.modulus);
    expect(key.$2, BigInt.from(65537));
    expect(client.modulus.bitLength, 2048);
    final again = ClientIdentity.fromJson(client.toJson());
    expect(again.modulus, client.modulus);
  });

  test('paquet Wake-on-LAN', () {
    final p = magicPacket(parseMac('04:42:1a:00:11:22')!);
    expect(p.length, 102);
    expect(p.sublist(0, 6), List.filled(6, 255));
    expect(p.sublist(6, 12), [4, 0x42, 0x1a, 0, 0x11, 0x22]);
    expect(parseMac('zz'), isNull);
  });

  test(
    'appairage + télécommande contre une fausse TV (TLS + certificat client)',
    () async {
      final ctx = SecurityContext()
        ..useCertificateChainBytes(utf8.encode(tv.certificatePem))
        ..usePrivateKeyBytes(utf8.encode(tv.privateKeyPem))
        ..setTrustedCertificatesBytes(utf8.encode(client.certificatePem));
      final pairSrv = await SecureServerSocket.bind(
        '127.0.0.1',
        0,
        ctx,
        requestClientCertificate: true,
      );
      final remoteSrv = await SecureServerSocket.bind(
        '127.0.0.1',
        0,
        ctx,
        requestClientCertificate: true,
      );
      const code = 'A1B2C3';
      var expected = pairingSecret(
        clientModulus: client.modulus,
        clientExponent: client.exponent,
        serverModulus: tv.modulus,
        serverExponent: tv.exponent,
        code: code,
      );
      // Le premier octet sert de contrôle : on fabrique un code cohérent.
      final realCode =
          expected[0].toRadixString(16).padLeft(2, '0').toUpperCase() +
          code.substring(2);
      expected = pairingSecret(
        clientModulus: client.modulus,
        clientExponent: client.exponent,
        serverModulus: tv.modulus,
        serverExponent: tv.exponent,
        code: realCode,
      );

      Uint8List? receivedSecret;
      BigInt? seenClientModulus;
      pairSrv.listen((sock) {
        seenClientModulus = rsaPublicKeyFromCertificate(
          sock.peerCertificate!.der,
        ).$1;
        final f = DelimitedFramer();
        ProtoWriter ok() => ProtoWriter()
          ..int32(1, 2)
          ..int32(2, 200);
        sock.listen((chunk) {
          for (final raw in f.add(chunk)) {
            final m = ProtoMessage.parse(raw);
            if (m.has(10)) {
              sock.add(
                (ok()..message(11, ProtoWriter()..string(1, 'TV')))
                    .toDelimited(),
              );
            }
            if (m.has(20)) {
              sock.add(
                (ok()..message(20, ProtoWriter()..int32(3, 1))).toDelimited(),
              );
            }
            if (m.has(30)) {
              sock.add((ok()..message(31, ProtoWriter())).toDelimited());
            }
            if (m.has(40)) {
              receivedSecret = m.messageOf(40)!.bytesOf(1);
              sock.add(
                (ok()..message(41, ProtoWriter()..bytes(1, receivedSecret!)))
                    .toDelimited(),
              );
            }
          }
        });
      });

      final pairing = _PortPairing('127.0.0.1', pairSrv.port, client);
      await pairing.run(realCode);
      expect(seenClientModulus, client.modulus);
      expect(receivedSecret, expected);

      // Session télécommande
      final keys = <int>[];
      final replies = <int>[];
      remoteSrv.listen((sock) {
        final f = DelimitedFramer();
        sock.add(
          (ProtoWriter()..message(1, ProtoWriter()..int32(1, 1))).toDelimited(),
        );
        sock.listen((chunk) {
          for (final raw in f.add(chunk)) {
            final m = ProtoMessage.parse(raw);
            replies.addAll(m.fields.keys);
            if (m.has(1)) {
              sock.add(
                (ProtoWriter()..message(2, ProtoWriter()..int32(1, 1)))
                    .toDelimited(),
              );
            }
            if (m.has(2)) {
              sock.add(
                (ProtoWriter()..message(40, ProtoWriter()..boolean(1, true)))
                    .toDelimited(),
              );
              sock.add(
                (ProtoWriter()..message(
                      50,
                      ProtoWriter()
                        ..int32(6, 100)
                        ..int32(7, 17),
                    ))
                    .toDelimited(),
              );
            }
            if (m.has(10)) keys.add(m.messageOf(10)!.intOf(1));
          }
        });
      });
      final remote = AndroidTvRemote.forTest(
        '127.0.0.1',
        remoteSrv.port,
        client,
      );
      final states = <TvState>[];
      remote.states.listen(states.add);
      await remote.connect();
      await Future.delayed(const Duration(milliseconds: 300));
      remote.sendKey(TvKey.volumeUp);
      await Future.delayed(const Duration(milliseconds: 300));
      expect(replies, containsAll([1, 2]));
      expect(keys, [TvKey.volumeUp]);
      expect(remote.state.isOn, true);
      expect(remote.state.volume, 17);
      await remote.disconnect();
      await pairSrv.close();
      await remoteSrv.close();
    },
  );
}

class _PortPairing {
  final AndroidTvPairing p;
  _PortPairing(String host, int port, ClientIdentity id)
    : p = AndroidTvPairing(host, id, port: port);
  Future<void> run(String code) async {
    await p.start();
    await p.finish(code);
  }
}
