// Partie macOS de l'agent : écrans (CoreGraphics), capture (screencapture),
// souris/clavier (CGEvent) et alimentation (pmset / System Events).
//
// Autorisations à donner une fois dans Réglages Système › Confidentialité et
// sécurité : « Enregistrement de l'écran » (image en direct) et
// « Accessibilité » (souris et clavier à distance).
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'displays.dart' show DisplayException;

final class CGPoint extends Struct {
  @Double()
  external double x;
  @Double()
  external double y;
}

final class CGSize extends Struct {
  @Double()
  external double width;
  @Double()
  external double height;
}

final class CGRect extends Struct {
  external CGPoint origin;
  external CGSize size;
}

final _cg = DynamicLibrary.open(
  '/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics',
);
final _cf = DynamicLibrary.open(
  '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation',
);

final _getOnline = _cg
    .lookupFunction<
      Int32 Function(Uint32, Pointer<Uint32>, Pointer<Uint32>),
      int Function(int, Pointer<Uint32>, Pointer<Uint32>)
    >('CGGetOnlineDisplayList');
final _bounds = _cg
    .lookupFunction<CGRect Function(Uint32), CGRect Function(int)>(
      'CGDisplayBounds',
    );
final _isBuiltin = _cg
    .lookupFunction<Uint32 Function(Uint32), int Function(int)>(
      'CGDisplayIsBuiltin',
    );
final _isMain = _cg.lookupFunction<Uint32 Function(Uint32), int Function(int)>(
  'CGDisplayIsMain',
);
final _isActive = _cg
    .lookupFunction<Uint32 Function(Uint32), int Function(int)>(
      'CGDisplayIsActive',
    );
final _copyMode = _cg
    .lookupFunction<Pointer Function(Uint32), Pointer Function(int)>(
      'CGDisplayCopyDisplayMode',
    );
final _copyAllModes = _cg
    .lookupFunction<
      Pointer Function(Uint32, Pointer),
      Pointer Function(int, Pointer)
    >('CGDisplayCopyAllDisplayModes');
final _modeW = _cg
    .lookupFunction<Size Function(Pointer), int Function(Pointer)>(
      'CGDisplayModeGetWidth',
    );
final _modeH = _cg
    .lookupFunction<Size Function(Pointer), int Function(Pointer)>(
      'CGDisplayModeGetHeight',
    );
final _modeHz = _cg
    .lookupFunction<Double Function(Pointer), double Function(Pointer)>(
      'CGDisplayModeGetRefreshRate',
    );
final _modeUsable = _cg
    .lookupFunction<Uint8 Function(Pointer), int Function(Pointer)>(
      'CGDisplayModeIsUsableForDesktopGUI',
    );
final _setMode = _cg
    .lookupFunction<
      Int32 Function(Uint32, Pointer, Pointer),
      int Function(int, Pointer, Pointer)
    >('CGDisplaySetDisplayMode');
final _modeRelease = _cg
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>(
      'CGDisplayModeRelease',
    );
final _arrayCount = _cf
    .lookupFunction<IntPtr Function(Pointer), int Function(Pointer)>(
      'CFArrayGetCount',
    );
final _arrayAt = _cf
    .lookupFunction<
      Pointer Function(Pointer, IntPtr),
      Pointer Function(Pointer, int)
    >('CFArrayGetValueAtIndex');
final _cfRelease = _cf
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>(
      'CFRelease',
    );

// ---------- Écrans ----------

class MacDisplay {
  final int id;
  final bool builtin, main, active;
  final double x, y, width, height;
  final int hz;
  final List<(int, int, int)> modes;
  MacDisplay(
    this.id,
    this.builtin,
    this.main,
    this.active,
    this.x,
    this.y,
    this.width,
    this.height,
    this.hz,
    this.modes,
  );

  Map<String, dynamic> toJson(int index) => {
    'id': '$id',
    'name': builtin ? 'Écran intégré' : 'Écran externe $index',
    'active': active,
    'primary': main,
    'connection': builtin ? 'Interne' : 'Externe',
    'width': width.round(),
    'height': height.round(),
    'hz': hz,
    'x': x.round(),
    'y': y.round(),
    'modes': [
      for (final (w, h, r) in modes) {'width': w, 'height': h, 'hz': r},
    ],
  };
}

List<int> _onlineIds() => using((arena) {
  final ids = arena<Uint32>(16);
  final count = arena<Uint32>();
  if (_getOnline(16, ids, count) != 0) return const [];
  return [for (var i = 0; i < count.value; i++) ids[i]];
});

List<(int, int, int)> _modesOf(int id) {
  final arr = _copyAllModes(id, nullptr);
  if (arr == nullptr) return const [];
  final seen = <(int, int, int)>{};
  try {
    for (var i = 0; i < _arrayCount(arr); i++) {
      final m = _arrayAt(arr, i);
      if (_modeUsable(m) == 0) continue;
      seen.add((_modeW(m), _modeH(m), _modeHz(m).round()));
    }
  } finally {
    _cfRelease(arr);
  }
  final list = seen.toList()
    ..sort((a, b) => (b.$1 * b.$2).compareTo(a.$1 * a.$2));
  return list;
}

List<MacDisplay> macDisplays() {
  final out = <MacDisplay>[];
  for (final id in _onlineIds()) {
    final b = _bounds(id);
    var hz = 60;
    final mode = _copyMode(id);
    if (mode != nullptr) {
      final r = _modeHz(mode).round();
      if (r > 0) hz = r;
      _modeRelease(mode);
    }
    out.add(
      MacDisplay(
        id,
        _isBuiltin(id) != 0,
        _isMain(id) != 0,
        _isActive(id) != 0,
        b.origin.x,
        b.origin.y,
        b.size.width,
        b.size.height,
        hz,
        _modesOf(id),
      ),
    );
  }
  // L'écran principal d'abord (même ordre que « screencapture -D »).
  out.sort((a, b) => (b.main ? 1 : 0) - (a.main ? 1 : 0));
  return out;
}

List<Map<String, dynamic>> macDisplaysJson() {
  final list = macDisplays();
  var ext = 0;
  return [for (final d in list) d.toJson(d.builtin ? 0 : ++ext)];
}

void macSetResolution(String id, int width, int height, int hz) {
  final did = int.tryParse(id);
  if (did == null) throw DisplayException('Écran inconnu');
  final arr = _copyAllModes(did, nullptr);
  if (arr == nullptr) throw DisplayException('Modes indisponibles');
  try {
    Pointer? best;
    for (var i = 0; i < _arrayCount(arr); i++) {
      final m = _arrayAt(arr, i);
      if (_modeUsable(m) == 0) continue;
      if (_modeW(m) != width || _modeH(m) != height) continue;
      if (hz > 0 && _modeHz(m).round() != hz) {
        best ??= m;
        continue;
      }
      best = m;
      break;
    }
    if (best == null) throw DisplayException('Résolution non disponible');
    final err = _setMode(did, best, nullptr);
    if (err != 0) throw DisplayException('macOS a refusé ($err)');
  } finally {
    _cfRelease(arr);
  }
}

// ---------- Capture ----------

/// Image JPEG de l'écran [id] réduite à [width] px.
/// Utilise les outils intégrés de macOS (screencapture + sips).
Future<Uint8List> macCaptureJpeg(String id, int width, int quality) async {
  final list = macDisplays();
  final index = list.indexWhere((d) => '${d.id}' == id);
  final dir = Directory.systemTemp;
  final raw = '${dir.path}/lhouse-cap-$id.jpg';
  final small = '${dir.path}/lhouse-cap-$id-s.jpg';
  final cap = await Process.run('/usr/sbin/screencapture', [
    '-x',
    '-t',
    'jpg',
    '-D',
    '${index < 0 ? 1 : index + 1}',
    raw,
  ]);
  if (cap.exitCode != 0 || !File(raw).existsSync()) {
    throw DisplayException(
      'Capture refusée : autorise « Enregistrement de l\'écran » pour l\'agent L House.',
    );
  }
  await Process.run('/usr/bin/sips', [
    '-s',
    'format',
    'jpeg',
    '-s',
    'formatOptions',
    '$quality',
    '--resampleWidth',
    '$width',
    raw,
    '--out',
    small,
  ]);
  final f = File(File(small).existsSync() ? small : raw);
  return f.readAsBytes();
}

// ---------- Souris et clavier ----------

final _mouseEvent = _cg
    .lookupFunction<
      Pointer Function(Pointer, Uint32, CGPoint, Uint32),
      Pointer Function(Pointer, int, CGPoint, int)
    >('CGEventCreateMouseEvent');
final _keyEvent = _cg
    .lookupFunction<
      Pointer Function(Pointer, Uint16, Uint8),
      Pointer Function(Pointer, int, int)
    >('CGEventCreateKeyboardEvent');
final _scrollEvent = _cg
    .lookupFunction<
      Pointer Function(Pointer, Uint32, Uint32, Int32, Int32, Int32),
      Pointer Function(Pointer, int, int, int, int, int)
    >('CGEventCreateScrollWheelEvent2');
final _setUnicode = _cg
    .lookupFunction<
      Void Function(Pointer, Size, Pointer<Uint16>),
      void Function(Pointer, int, Pointer<Uint16>)
    >('CGEventKeyboardSetUnicodeString');
final _setFlags = _cg
    .lookupFunction<
      Void Function(Pointer, Uint64),
      void Function(Pointer, int)
    >('CGEventSetFlags');
final _post = _cg
    .lookupFunction<
      Void Function(Uint32, Pointer),
      void Function(int, Pointer)
    >('CGEventPost');

double _x = 0, _y = 0;
String? _held;

void _postMouse(int type, int button) {
  using((arena) {
    final p = arena<CGPoint>();
    p.ref
      ..x = _x
      ..y = _y;
    final e = _mouseEvent(nullptr, type, p.ref, button);
    if (e == nullptr) return;
    _post(0, e);
    _cfRelease(e);
  });
}

const _downType = {'left': 1, 'right': 3, 'middle': 25};
const _upType = {'left': 2, 'right': 4, 'middle': 26};
const _dragType = {'left': 6, 'right': 7, 'middle': 27};
const _buttonNo = {'left': 0, 'right': 1, 'middle': 2};

void macMoveTo(double x, double y) {
  _x = x;
  _y = y;
  final held = _held;
  if (held != null) {
    _postMouse(_dragType[held]!, _buttonNo[held]!);
  } else {
    _postMouse(5, 0);
  }
}

void macButton(String which, bool down) {
  _held = down ? which : null;
  _postMouse((down ? _downType : _upType)[which] ?? 1, _buttonNo[which] ?? 0);
}

void macClick(String which) {
  macButton(which, true);
  macButton(which, false);
}

void macScroll(double notches) {
  final e = _scrollEvent(nullptr, 1, 1, (notches * 3).round(), 0, 0);
  if (e == nullptr) return;
  _post(0, e);
  _cfRelease(e);
}

void macTypeText(String text) {
  for (final unit in text.codeUnits) {
    if (unit == 10 || unit == 13) {
      macPressKey(0x0D);
      continue;
    }
    for (final down in [true, false]) {
      final e = _keyEvent(nullptr, 0, down ? 1 : 0);
      if (e == nullptr) continue;
      using((arena) {
        final buf = arena<Uint16>()..value = unit;
        _setUnicode(e, 1, buf);
      });
      _post(0, e);
      _cfRelease(e);
    }
  }
}

/// Codes Windows (VK_*) envoyés par l'app → codes de touches Mac.
const _vkToMac = {
  0x08: 51,
  0x09: 48,
  0x0D: 36,
  0x1B: 53,
  0x20: 49,
  0x2E: 117, // ⌫ ⇥ ↩ ⎋ espace ⌦
  0x21: 116, 0x22: 121, 0x23: 119, 0x24: 115, // page ↑ ↓, fin, début
  0x25: 123, 0x26: 126, 0x27: 124, 0x28: 125, // flèches
  0x41: 0, 0x42: 11, 0x43: 8, 0x44: 2, 0x45: 14, 0x46: 3, 0x47: 5, 0x48: 4,
  0x49: 34, 0x4A: 38, 0x4B: 40, 0x4C: 37, 0x4D: 46, 0x4E: 45, 0x4F: 31,
  0x50: 35, 0x51: 12, 0x52: 15, 0x53: 1, 0x54: 17, 0x55: 32, 0x56: 9,
  0x57: 13, 0x58: 7, 0x59: 16, 0x5A: 6,
  0x30: 29, 0x31: 18, 0x32: 19, 0x33: 20, 0x34: 21, 0x35: 23, 0x36: 22,
  0x37: 26, 0x38: 28, 0x39: 25,
  0x70: 122, 0x71: 120, 0x72: 99, 0x73: 118, 0x74: 96, 0x75: 97, // F1–F6
  0x76: 98, 0x77: 100, 0x78: 101, 0x79: 109, 0x7A: 103, 0x7B: 111, // F7–F12
};

/// Ctrl devient ⌘ (Ctrl+C copie aussi sur Mac) et Windows devient ⌃.
const _modFlag = {
  0x10: 0x20000, // Maj
  0x11: 0x100000, // Ctrl → ⌘
  0x12: 0x80000, // Alt → ⌥
  0x5B: 0x40000, // Windows → ⌃
};

void macPressKey(int vk, {List<int> modifiers = const []}) {
  final code = _vkToMac[vk];
  if (code == null) return;
  var flags = 0;
  for (final m in modifiers) {
    flags |= _modFlag[m] ?? 0;
  }
  for (final down in [true, false]) {
    final e = _keyEvent(nullptr, code, down ? 1 : 0);
    if (e == nullptr) continue;
    if (flags != 0) _setFlags(e, flags);
    _post(0, e);
    _cfRelease(e);
  }
}

// ---------- État de l'écran ----------

final _mainDisplay = _cg.lookupFunction<Uint32 Function(), int Function()>(
  'CGMainDisplayID',
);
final _displayAsleep = _cg
    .lookupFunction<Int32 Function(Uint32), int Function(int)>(
      'CGDisplayIsAsleep',
    );
final _sessionDict = _cg.lookupFunction<Pointer Function(), Pointer Function()>(
  'CGSessionCopyCurrentDictionary',
);
final _cfStr = _cf
    .lookupFunction<
      Pointer Function(Pointer, Pointer<Utf8>, Uint32),
      Pointer Function(Pointer, Pointer<Utf8>, int)
    >('CFStringCreateWithCString');
final _dictGet = _cf
    .lookupFunction<
      Pointer Function(Pointer, Pointer),
      Pointer Function(Pointer, Pointer)
    >('CFDictionaryGetValue');
final _boolValue = _cf
    .lookupFunction<Uint8 Function(Pointer), int Function(Pointer)>(
      'CFBooleanGetValue',
    );

/// Écran principal en veille.
bool macScreenAsleep() {
  try {
    return _displayAsleep(_mainDisplay()) != 0;
  } catch (_) {
    return false;
  }
}

/// Session verrouillée (écran de connexion affiché).
bool macLocked() {
  try {
    final dict = _sessionDict();
    if (dict == nullptr) return false;
    final key = using(
      (a) => _cfStr(
        nullptr,
        'CGSSessionScreenIsLocked'.toNativeUtf8(allocator: a),
        0x08000100, // kCFStringEncodingUTF8
      ),
    );
    final v = _dictGet(dict, key);
    final locked = v != nullptr && _boolValue(v) != 0;
    _cfRelease(key);
    _cfRelease(dict);
    return locked;
  } catch (_) {
    return false;
  }
}

// ---------- Alimentation ----------

Future<void> macPower(String action) async {
  switch (action) {
    case 'shutdown':
      await Process.run('/usr/bin/osascript', [
        '-e',
        'tell application "System Events" to shut down',
      ]);
    case 'restart':
      await Process.run('/usr/bin/osascript', [
        '-e',
        'tell application "System Events" to restart',
      ]);
    case 'sleep':
      await Process.run('/usr/bin/pmset', ['sleepnow']);
    case 'lock':
      await Process.run('/usr/bin/pmset', ['displaysleepnow']);
  }
}
