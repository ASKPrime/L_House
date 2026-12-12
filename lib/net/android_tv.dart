// Protocole « Android TV Remote v2 » : celui qu'utilise l'application
// Google TV sur téléphone. Compatible avec les TV Google TV / Android TV
// (TCL, Sony, Philips…), les boîtiers Android TV et les décodeurs Android TV
// des opérateurs. Port 6467 pour l'appairage (code à 6 caractères affiché sur
// la TV), port 6466 pour la télécommande.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pointycastle/digests/sha256.dart';

import 'certificate.dart';
import 'proto.dart';

const int kPairingPort = 6467;
const int kRemotePort = 6466;

/// Codes de touches Android (KeyEvent).
class TvKey {
  static const home = 3,
      back = 4,
      dpadUp = 19,
      dpadDown = 20,
      dpadLeft = 21,
      dpadRight = 22,
      dpadCenter = 23,
      volumeUp = 24,
      volumeDown = 25,
      power = 26,
      menu = 82,
      playPause = 85,
      next = 87,
      previous = 88,
      mute = 164,
      channelUp = 166,
      channelDown = 167,
      guide = 172,
      settings = 176,
      tvInput = 178,
      hdmi1 = 243,
      hdmi2 = 244,
      hdmi3 = 245,
      hdmi4 = 246;
  static int digit(int n) => 7 + n;
}

class TvException implements Exception {
  final String message;
  TvException(this.message);
  @override
  String toString() => message;
}

SecurityContext _context(ClientIdentity id) =>
    SecurityContext(withTrustedRoots: false)
      ..useCertificateChainBytes(utf8.encode(id.certificatePem))
      ..usePrivateKeyBytes(utf8.encode(id.privateKeyPem));

Future<SecureSocket> _connect(String host, int port, ClientIdentity id) {
  return SecureSocket.connect(
    host,
    port,
    context: _context(id),
    onBadCertificate: (_) => true, // la TV utilise un certificat auto-signé
    timeout: const Duration(seconds: 4),
  );
}

/// Connexion qui délivre les messages protobuf un par un.
class _Framed {
  final SecureSocket socket;
  final _framer = DelimitedFramer();
  final _queue = <ProtoMessage>[];
  Completer<ProtoMessage>? _waiting;
  Object? _error;
  bool closed = false;
  void Function(ProtoMessage)? onMessage;
  void Function()? onClosed;

  _Framed(this.socket) {
    socket.listen(
      (chunk) {
        for (final m in _framer.add(chunk)) {
          final msg = ProtoMessage.parse(m);
          if (onMessage != null) {
            onMessage!(msg);
          } else if (_waiting != null) {
            final w = _waiting!;
            _waiting = null;
            w.complete(msg);
          } else {
            _queue.add(msg);
          }
        }
      },
      onError: (Object e) {
        _error = e;
        _finish();
      },
      onDone: _finish,
      cancelOnError: true,
    );
  }

  void _finish() {
    closed = true;
    _waiting?.completeError(
      _error ?? TvException('Connexion fermée par la TV'),
    );
    _waiting = null;
    onClosed?.call();
  }

  Future<ProtoMessage> next({Duration timeout = const Duration(seconds: 10)}) {
    if (_queue.isNotEmpty) return Future.value(_queue.removeAt(0));
    if (closed) {
      return Future.error(_error ?? TvException('Connexion fermée par la TV'));
    }
    _waiting = Completer();
    return _waiting!.future.timeout(
      timeout,
      onTimeout: () {
        _waiting = null;
        throw TvException('La TV ne répond pas');
      },
    );
  }

  void send(ProtoWriter w) => socket.add(w.toDelimited());
  Future<void> close() async {
    closed = true;
    await socket.close();
  }
}

/// Appairage en deux temps : [start] fait apparaître le code sur la TV,
/// puis [finish] l'envoie.
class AndroidTvPairing {
  final String host;
  final ClientIdentity identity;
  final String clientName;
  final int port;
  _Framed? _conn;

  AndroidTvPairing(
    this.host,
    this.identity, {
    this.clientName = 'Maison',
    this.port = kPairingPort,
  });

  ProtoWriter _outer() => ProtoWriter()
    ..int32(1, 2) // protocol_version
    ..int32(2, 200); // status OK

  Future<ProtoMessage> _expect(int field) async {
    final m = await _conn!.next();
    final status = m.intOf(2);
    if (status != 200) {
      throw TvException(
        status == 402
            ? 'Code incorrect'
            : 'La TV a refusé l\'appairage (code $status)',
      );
    }
    if (!m.has(field)) throw TvException('Réponse inattendue de la TV');
    return m;
  }

  ProtoWriter _encoding() => ProtoWriter()
    ..int32(1, 3) // HEXADECIMAL
    ..int32(2, 6); // 6 symboles

  Future<void> start() async {
    final socket = await _connect(host, port, identity);
    _conn = _Framed(socket);
    _conn!.send(
      _outer()..message(
        10,
        ProtoWriter()
          ..string(1, 'atvremote')
          ..string(2, clientName),
      ),
    );
    await _expect(11);
    _conn!.send(
      _outer()..message(
        20,
        ProtoWriter()
          ..message(1, _encoding())
          ..int32(3, 1),
      ),
    ); // rôle préféré : INPUT
    await _expect(20);
    _conn!.send(
      _outer()..message(
        30,
        ProtoWriter()
          ..message(1, _encoding())
          ..int32(2, 1),
      ),
    );
    await _expect(31);
  }

  Future<void> finish(String code) async {
    final c = code.trim().toUpperCase();
    if (!RegExp(r'^[0-9A-F]{6}$').hasMatch(c)) {
      throw TvException('Le code doit faire 6 caractères (0-9, A-F)');
    }
    final serverDer = _conn!.socket.peerCertificate?.der;
    if (serverDer == null) throw TvException('Certificat de la TV introuvable');
    final server = rsaPublicKeyFromCertificate(serverDer);
    final secret = pairingSecret(
      clientModulus: identity.modulus,
      clientExponent: identity.exponent,
      serverModulus: server.$1,
      serverExponent: server.$2,
      code: c,
    );
    if (secret[0] != int.parse(c.substring(0, 2), radix: 16)) {
      throw TvException('Code incorrect');
    }
    _conn!.send(_outer()..message(40, ProtoWriter()..bytes(1, secret)));
    await _expect(41);
    await _conn!.close();
  }

  Future<void> cancel() async => _conn?.close();
}

Uint8List _hexBytes(String hex) {
  final h = hex.length.isOdd ? '0$hex' : hex;
  return Uint8List.fromList([
    for (var i = 0; i < h.length; i += 2)
      int.parse(h.substring(i, i + 2), radix: 16),
  ]);
}

/// SHA-256(modulus client, exposant client, modulus TV, exposant TV, code[2:]).
Uint8List pairingSecret({
  required BigInt clientModulus,
  required BigInt clientExponent,
  required BigInt serverModulus,
  required BigInt serverExponent,
  required String code,
}) {
  final d = SHA256Digest();
  for (final part in [
    _hexBytes(clientModulus.toRadixString(16)),
    _hexBytes('0${clientExponent.toRadixString(16)}'),
    _hexBytes(serverModulus.toRadixString(16)),
    _hexBytes('0${serverExponent.toRadixString(16)}'),
    _hexBytes(code.substring(2)),
  ]) {
    d.update(part, 0, part.length);
  }
  final out = Uint8List(32);
  d.doFinal(out, 0);
  return out;
}

class TvState {
  final bool connected;
  final bool? isOn;
  final int? volume;
  final int? volumeMax;
  final bool? muted;
  final String? app;
  const TvState({
    this.connected = false,
    this.isOn,
    this.volume,
    this.volumeMax,
    this.muted,
    this.app,
  });
}

/// Session de télécommande (port 6466) après appairage.
class AndroidTvRemote {
  final String host;
  final ClientIdentity identity;
  final int port;
  _Framed? _conn;
  TvState _state = const TvState();
  final _states = StreamController<TvState>.broadcast();

  AndroidTvRemote(this.host, this.identity) : port = kRemotePort;
  AndroidTvRemote.forTest(this.host, this.port, this.identity);

  Stream<TvState> get states => _states.stream;
  TvState get state => _state;
  DateTime _lastSeen = DateTime.now();

  /// Connexion vivante : la TV envoie un ping toutes les ~5 s. Sans nouvelles
  /// depuis 20 s (TV éteinte puis rallumée ailleurs), la connexion est morte
  /// et son état n'est plus fiable.
  bool get isConnected {
    final c = _conn;
    if (c == null || c.closed) return false;
    if (DateTime.now().difference(_lastSeen).inSeconds > 20) {
      _conn = null;
      unawaited(c.close().catchError((_) {}));
      _set(const TvState());
      return false;
    }
    return true;
  }

  void _set(TvState s) {
    _state = s;
    _states.add(s);
  }

  /// Lève une [TvException] avec needsPairing si la TV refuse le certificat.
  Future<void>? _connecting;

  /// Une seule connexion à la fois : deux connexions simultanées avec le même
  /// certificat font couper l'une par la TV, ce qui passait pour un refus
  /// d'association.
  Future<void> connect() {
    if (isConnected) return Future.value();
    return _connecting ??= _connect1().whenComplete(() => _connecting = null);
  }

  Future<void> _connect1() async {
    if (isConnected) return;
    SecureSocket socket;
    try {
      socket = await _connect(host, port, identity);
    } on HandshakeException {
      throw TvException('pairing');
    }
    final conn = _Framed(socket);
    _conn = conn;
    _lastSeen = DateTime.now();
    final ready = Completer<void>();
    conn.onClosed = () {
      _set(const TvState());
      if (!ready.isCompleted) ready.completeError(TvException('pairing'));
    };
    conn.onMessage = (m) {
      _handle(m);
      if (!ready.isCompleted && (m.has(2) || m.has(40))) ready.complete();
    };
    await ready.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () {
        if (!conn.closed) return; // connecté mais silencieux : on continue
        throw TvException('La TV ne répond pas');
      },
    );
    _set(
      TvState(
        connected: true,
        isOn: _state.isOn,
        volume: _state.volume,
        volumeMax: _state.volumeMax,
        muted: _state.muted,
        app: _state.app,
      ),
    );
  }

  void _handle(ProtoMessage m) {
    _lastSeen = DateTime.now();
    final reply = ProtoWriter();
    if (m.has(1)) {
      final info = m.messageOf(1)?.messageOf(2);
      reply.message(
        1,
        ProtoWriter()
          ..int32(1, 622) // fonctions : ping, touches, IME, alim, volume, liens
          ..message(
            2,
            ProtoWriter()
              ..string(1, 'Maison')
              ..string(2, 'Maison')
              ..int32(3, 1)
              ..string(4, '1')
              ..string(5, 'atvremote')
              ..string(6, '1.0.0'),
          ),
      );
      _conn!.send(reply);
      if (info != null) {
        // modèle et fabricant de la TV, utiles pour l'affichage
      }
    } else if (m.has(2)) {
      _conn!.send(reply..message(2, ProtoWriter()..int32(1, 622)));
    } else if (m.has(8)) {
      final val = m.messageOf(8)?.intOf(1) ?? 0;
      _conn!.send(reply..message(9, ProtoWriter()..int32(1, val)));
    } else if (m.has(40)) {
      final on = m.messageOf(40)!.intOf(1) == 1;
      _set(
        TvState(
          connected: true,
          isOn: on,
          volume: _state.volume,
          volumeMax: _state.volumeMax,
          muted: _state.muted,
          app: _state.app,
        ),
      );
    } else if (m.has(50)) {
      final v = m.messageOf(50)!;
      _set(
        TvState(
          connected: true,
          isOn: _state.isOn,
          volumeMax: v.intOf(6),
          volume: v.intOf(7),
          muted: v.intOf(8) == 1,
          app: _state.app,
        ),
      );
    } else if (m.has(20)) {
      final app = m.messageOf(20)?.messageOf(1)?.stringOf(12);
      if (app != null) {
        _set(
          TvState(
            connected: true,
            // Une app qui s'ouvre : la TV est forcément allumée.
            isOn: true,
            volume: _state.volume,
            volumeMax: _state.volumeMax,
            muted: _state.muted,
            app: app,
          ),
        );
      }
    }
  }

  void sendKey(int keyCode, {int direction = 3}) {
    if (!isConnected) throw TvException('TV non connectée');
    _conn!.send(
      ProtoWriter()..message(
        10,
        ProtoWriter()
          ..int32(1, keyCode)
          ..int32(2, direction),
      ),
    );
  }

  /// Ouvre une application via un lien (ex. https://www.netflix.com/title).
  void launchApp(String link) {
    if (!isConnected) throw TvException('TV non connectée');
    _conn!.send(ProtoWriter()..message(90, ProtoWriter()..string(1, link)));
  }

  Future<void> disconnect() async {
    await _conn?.close();
    _conn = null;
    _set(const TvState());
  }
}
