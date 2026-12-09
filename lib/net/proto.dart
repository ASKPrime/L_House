// Encodeur / décodeur Protocol Buffers minimal (suffisant pour le protocole
// Android TV Remote v2). Évite une dépendance et une étape de génération.
import 'dart:convert';
import 'dart:typed_data';

class ProtoWriter {
  final BytesBuilder _b = BytesBuilder(copy: false);

  static Uint8List varint(int value) {
    final out = <int>[];
    var v = value;
    if (v < 0) {
      // int32 négatif : encodé sur 10 octets (complément à deux 64 bits).
      v = v.toUnsigned(64);
    }
    while (true) {
      final byte = v & 0x7f;
      v = v >>> 7;
      if (v == 0) {
        out.add(byte);
        break;
      }
      out.add(byte | 0x80);
    }
    return Uint8List.fromList(out);
  }

  void _tag(int field, int wire) => _b.add(varint((field << 3) | wire));

  void int32(int field, int value) {
    _tag(field, 0);
    _b.add(varint(value));
  }

  void boolean(int field, bool value) => int32(field, value ? 1 : 0);

  void bytes(int field, List<int> value) {
    _tag(field, 2);
    _b.add(varint(value.length));
    _b.add(value);
  }

  void string(int field, String value) => bytes(field, utf8.encode(value));

  void message(int field, ProtoWriter sub) => bytes(field, sub.toBytes());

  Uint8List toBytes() => _b.toBytes();

  /// Préfixe la longueur (varint), format utilisé sur le fil par les TV.
  Uint8List toDelimited() {
    final body = toBytes();
    return Uint8List.fromList([...varint(body.length), ...body]);
  }
}

/// Message décodé : numéro de champ -> liste de valeurs (int ou Uint8List).
class ProtoMessage {
  final Map<int, List<Object>> fields;
  ProtoMessage(this.fields);

  bool has(int f) => fields.containsKey(f);
  int intOf(int f, [int def = 0]) {
    final v = fields[f];
    if (v == null || v.isEmpty || v.first is! int) return def;
    return v.first as int;
  }

  Uint8List? bytesOf(int f) {
    final v = fields[f];
    if (v == null || v.isEmpty || v.first is! Uint8List) return null;
    return v.first as Uint8List;
  }

  String? stringOf(int f) {
    final b = bytesOf(f);
    return b == null ? null : utf8.decode(b, allowMalformed: true);
  }

  ProtoMessage? messageOf(int f) {
    final b = bytesOf(f);
    return b == null ? null : ProtoMessage.parse(b);
  }

  static ProtoMessage parse(Uint8List data) {
    final r = _Reader(data);
    final map = <int, List<Object>>{};
    while (!r.done) {
      final key = r.varint();
      final field = key >> 3;
      final wire = key & 7;
      Object value;
      switch (wire) {
        case 0:
          value = r.varint();
        case 1:
          value = r.take(8);
        case 2:
          value = r.take(r.varint());
        case 5:
          value = r.take(4);
        default:
          throw FormatException('Type protobuf inconnu: $wire');
      }
      map.putIfAbsent(field, () => []).add(value);
    }
    return ProtoMessage(map);
  }
}

class _Reader {
  final Uint8List d;
  int i = 0;
  _Reader(this.d);
  bool get done => i >= d.length;

  int varint() {
    var shift = 0;
    var result = 0;
    while (true) {
      if (i >= d.length) throw const FormatException('varint tronqué');
      final b = d[i++];
      result |= (b & 0x7f) << shift;
      if (b & 0x80 == 0) return result;
      shift += 7;
    }
  }

  Uint8List take(int n) {
    if (i + n > d.length) throw const FormatException('message tronqué');
    final out = Uint8List.sublistView(d, i, i + n);
    i += n;
    return out;
  }
}

/// Découpe un flux d'octets en messages préfixés par leur longueur.
class DelimitedFramer {
  final List<int> _buf = [];

  List<Uint8List> add(List<int> chunk) {
    _buf.addAll(chunk);
    final out = <Uint8List>[];
    while (true) {
      var shift = 0, len = 0, pos = 0;
      var complete = false;
      while (pos < _buf.length) {
        final b = _buf[pos++];
        len |= (b & 0x7f) << shift;
        if (b & 0x80 == 0) {
          complete = true;
          break;
        }
        shift += 7;
      }
      if (!complete || _buf.length < pos + len) break;
      out.add(Uint8List.fromList(_buf.sublist(pos, pos + len)));
      _buf.removeRange(0, pos + len);
    }
    return out;
  }
}
