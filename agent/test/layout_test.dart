import 'dart:typed_data';

import 'package:maison_agent/displays.dart';
import 'package:maison_agent/input.dart';
import 'package:test/test.dart';

void main() {
  test('lecture/écriture des champs d\'un chemin d\'affichage', () {
    final p = Uint8List(72);
    final b = ByteData.sublistView(p);
    b.setUint32(8, 3, Endian.little); // sourceId
    b.setUint32(20, 0x1234, Endian.little); // adaptateur cible
    b.setUint32(28, 7, Endian.little); // targetId
    b.setUint32(36, 5, Endian.little); // HDMI
    b.setInt32(60, 1, Endian.little); // targetAvailable
    expect(p.sourceId, 3);
    expect(p.targetId, 7);
    expect(p.outputTechnology, 5);
    expect(p.targetAvailable, isTrue);
    expect(p.isActive, isFalse);
    p
      ..flags = pathActive
      ..sourceModeIdx = modeIdxInvalid
      ..targetModeIdx = modeIdxInvalid;
    expect(p.isActive, isTrue);
    expect(b.getUint32(12, Endian.little), 0xffffffff);
    expect(b.getUint32(32, Endian.little), 0xffffffff);
    expect(p.targetKey, '0_4660_7');
  });

  test('structures INPUT de SendInput (64 bits)', () {
    final m = ByteData.sublistView(mouseInput(0x800, data: -240));
    expect(m.lengthInBytes, 40);
    expect(m.getUint32(0, Endian.little), 0);
    expect(m.getInt32(16, Endian.little), -240);
    expect(m.getUint32(20, Endian.little), 0x800);
    final k = ByteData.sublistView(keyInput(scan: 0xE9, flags: 0x4));
    expect(k.getUint32(0, Endian.little), 1);
    expect(k.getUint16(10, Endian.little), 0xE9);
    expect(k.getUint32(12, Endian.little), 0x4);
  });
}
