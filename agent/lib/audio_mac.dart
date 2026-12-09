// macOS : sorties audio (CoreAudio) et Bluetooth (outil « blueutil »,
// installé par « Installer l'agent sur le Mac.command » si Homebrew est là).
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

final class _Addr extends Struct {
  @Uint32()
  external int selector;
  @Uint32()
  external int scope;
  @Uint32()
  external int element;
}

final _ca = DynamicLibrary.open(
  '/System/Library/Frameworks/CoreAudio.framework/CoreAudio',
);
final _cf = DynamicLibrary.open(
  '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation',
);

final _getSize = _ca
    .lookupFunction<
      Int32 Function(Uint32, Pointer<_Addr>, Uint32, Pointer, Pointer<Uint32>),
      int Function(int, Pointer<_Addr>, int, Pointer, Pointer<Uint32>)
    >('AudioObjectGetPropertyDataSize');
final _getData = _ca
    .lookupFunction<
      Int32 Function(
        Uint32,
        Pointer<_Addr>,
        Uint32,
        Pointer,
        Pointer<Uint32>,
        Pointer,
      ),
      int Function(int, Pointer<_Addr>, int, Pointer, Pointer<Uint32>, Pointer)
    >('AudioObjectGetPropertyData');
final _setData = _ca
    .lookupFunction<
      Int32 Function(Uint32, Pointer<_Addr>, Uint32, Pointer, Uint32, Pointer),
      int Function(int, Pointer<_Addr>, int, Pointer, int, Pointer)
    >('AudioObjectSetPropertyData');
final _cfGetCString = _cf
    .lookupFunction<
      Uint8 Function(Pointer, Pointer<Utf8>, IntPtr, Uint32),
      int Function(Pointer, Pointer<Utf8>, int, int)
    >('CFStringGetCString');
final _cfRelease = _cf
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>(
      'CFRelease',
    );

int _fourcc(String s) =>
    s.codeUnits.fold(0, (v, c) => (v << 8) | c) & 0xFFFFFFFF;

final _kDevices = _fourcc('dev#');
final _kDefaultOut = _fourcc('dOut');
final _kStreams = _fourcc('stm#');
final _kName = _fourcc('lnam');
final _kGlobal = _fourcc('glob');
final _kOutput = _fourcc('outp');
const _kSystem = 1;

List<int> _devices() => using((a) {
  final addr = a<_Addr>()
    ..ref.selector = _kDevices
    ..ref.scope = _kGlobal
    ..ref.element = 0;
  final size = a<Uint32>();
  if (_getSize(_kSystem, addr, 0, nullptr, size) != 0) return const <int>[];
  final buf = a<Uint32>(size.value ~/ 4);
  if (_getData(_kSystem, addr, 0, nullptr, size, buf) != 0) {
    return const <int>[];
  }
  return [for (var i = 0; i < size.value ~/ 4; i++) buf[i]];
});

bool _hasOutput(int id) => using((a) {
  final addr = a<_Addr>()
    ..ref.selector = _kStreams
    ..ref.scope = _kOutput
    ..ref.element = 0;
  final size = a<Uint32>();
  return _getSize(id, addr, 0, nullptr, size) == 0 && size.value > 0;
});

String _name(int id) => using((a) {
  final addr = a<_Addr>()
    ..ref.selector = _kName
    ..ref.scope = _kGlobal
    ..ref.element = 0;
  final size = a<Uint32>()..value = sizeOf<IntPtr>();
  final ref = a<Pointer>();
  if (_getData(id, addr, 0, nullptr, size, ref) != 0 || ref.value == nullptr) {
    return 'Sortie $id';
  }
  final buf = a<Uint8>(512).cast<Utf8>();
  final ok = _cfGetCString(ref.value, buf, 512, 0x08000100); // UTF-8
  _cfRelease(ref.value);
  return ok != 0 ? buf.toDartString() : 'Sortie $id';
});

int _defaultOutput() => using((a) {
  final addr = a<_Addr>()
    ..ref.selector = _kDefaultOut
    ..ref.scope = _kGlobal
    ..ref.element = 0;
  final size = a<Uint32>()..value = 4;
  final out = a<Uint32>();
  return _getData(_kSystem, addr, 0, nullptr, size, out) == 0 ? out.value : 0;
});

void macSetOutput(String id) {
  final dev = int.parse(id);
  using((a) {
    final addr = a<_Addr>()
      ..ref.selector = _kDefaultOut
      ..ref.scope = _kGlobal
      ..ref.element = 0;
    final v = a<Uint32>()..value = dev;
    final err = _setData(_kSystem, addr, 0, nullptr, 4, v);
    if (err != 0) throw Exception('macOS a refusé ($err)');
  });
}

String? _blueutil() {
  // Fourni dans L House.app (Contents/Resources), sinon Homebrew.
  final bundled =
      '${File(Platform.resolvedExecutable).parent.parent.path}/Resources/blueutil';
  for (final p in [
    bundled,
    '/opt/homebrew/bin/blueutil',
    '/usr/local/bin/blueutil',
  ]) {
    if (File(p).existsSync()) return p;
  }
  return null;
}

Future<Map<String, dynamic>> macAudio() async {
  final def = _defaultOutput();
  final outputs = [
    for (final id in _devices())
      if (_hasOutput(id))
        {'id': '$id', 'name': _name(id), 'default': id == def},
  ];
  final bt = <Map<String, dynamic>>[];
  final tool = _blueutil();
  if (tool != null) {
    final r = await Process.run(tool, ['--paired', '--format', 'json']);
    if (r.exitCode == 0) {
      for (final d in jsonDecode('${r.stdout}') as List) {
        final name = '${d['name'] ?? ''}';
        final lower = name.toLowerCase();
        bt.add({
          'address': '${d['address']}',
          'name': name,
          'connected': d['connected'] == true,
          'kind': lower.contains('controller') || lower.contains('manette')
              ? 'controller'
              : 'audio',
        });
      }
    }
  }
  return {'outputs': outputs, 'bluetooth': bt};
}

Future<void> macBluetooth(String address, bool connect) async {
  final tool = _blueutil();
  if (tool == null) {
    throw Exception('Installe blueutil : brew install blueutil');
  }
  final r = await Process.run(tool, [
    connect ? '--connect' : '--disconnect',
    address,
  ]);
  if (r.exitCode != 0) throw Exception('${r.stderr}'.trim());
}
