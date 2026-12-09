// Souris et clavier à distance (SetCursorPos + SendInput).
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

typedef _SetCursorPosC = Int32 Function(Int32, Int32);
typedef _SetCursorPos = int Function(int, int);
typedef _SendInputC = Uint32 Function(Uint32, Pointer<Uint8>, Int32);
typedef _SendInput = int Function(int, Pointer<Uint8>, int);

final _user32 = DynamicLibrary.open('user32.dll');
final _setCursorPos = _user32.lookupFunction<_SetCursorPosC, _SetCursorPos>(
  'SetCursorPos',
);
final _sendInput = _user32.lookupFunction<_SendInputC, _SendInput>('SendInput');

const _inputSize = 40; // sizeof(INPUT) en 64 bits

/// Structure INPUT pour la souris (type 0) ou le clavier (type 1).
Uint8List mouseInput(int flags, {int data = 0}) {
  final b = Uint8List(_inputSize);
  final d = ByteData.sublistView(b);
  d.setUint32(0, 0, Endian.little);
  d.setInt32(16, data, Endian.little); // mouseData
  d.setUint32(20, flags, Endian.little); // dwFlags
  return b;
}

Uint8List keyInput({int vk = 0, int scan = 0, int flags = 0}) {
  final b = Uint8List(_inputSize);
  final d = ByteData.sublistView(b);
  d.setUint32(0, 1, Endian.little);
  d.setUint16(8, vk, Endian.little);
  d.setUint16(10, scan, Endian.little);
  d.setUint32(12, flags, Endian.little);
  return b;
}

void _send(List<Uint8List> inputs) {
  if (inputs.isEmpty) return;
  using((arena) {
    final p = arena<Uint8>(inputs.length * _inputSize);
    final view = p.asTypedList(inputs.length * _inputSize);
    for (var i = 0; i < inputs.length; i++) {
      view.setRange(i * _inputSize, (i + 1) * _inputSize, inputs[i]);
    }
    _sendInput(inputs.length, p, _inputSize);
  });
}

void moveTo(int x, int y) => _setCursorPos(x, y);

const _down = {'left': 0x2, 'right': 0x8, 'middle': 0x20};
const _up = {'left': 0x4, 'right': 0x10, 'middle': 0x40};

void button(String which, bool down) =>
    _send([mouseInput((down ? _down : _up)[which] ?? 0x2)]);

void click(String which) =>
    _send([mouseInput(_down[which] ?? 0x2), mouseInput(_up[which] ?? 0x4)]);

/// [notches] positif = vers le haut.
void scroll(double notches) =>
    _send([mouseInput(0x800, data: (notches * 120).round())]);

void typeText(String text) {
  final inputs = <Uint8List>[];
  for (final unit in text.codeUnits) {
    final ch = unit == 10 ? 13 : unit;
    if (ch == 13) {
      inputs
        ..add(keyInput(vk: 0x0D))
        ..add(keyInput(vk: 0x0D, flags: 0x2));
      continue;
    }
    inputs
      ..add(keyInput(scan: ch, flags: 0x4)) // KEYEVENTF_UNICODE
      ..add(keyInput(scan: ch, flags: 0x4 | 0x2));
  }
  _send(inputs);
}

/// Touche virtuelle (VK_*), avec modificateurs éventuels (VK maintenus).
void pressKey(int vk, {List<int> modifiers = const []}) {
  const extended = {
    0x21,
    0x22,
    0x23,
    0x24,
    0x25,
    0x26,
    0x27,
    0x28,
    0x2D,
    0x2E,
    0x5B,
  };
  int f(int k) => extended.contains(k) ? 0x1 : 0;
  _send([
    for (final m in modifiers) keyInput(vk: m, flags: f(m)),
    keyInput(vk: vk, flags: f(vk)),
    keyInput(vk: vk, flags: f(vk) | 0x2),
    for (final m in modifiers.reversed) keyInput(vk: m, flags: f(m) | 0x2),
  ]);
}

typedef _OpenInputDesktopC = IntPtr Function(Uint32, Int32, Uint32);
typedef _OpenInputDesktop = int Function(int, int, int);
typedef _CloseDesktopC = Int32 Function(IntPtr);
typedef _CloseDesktop = int Function(int);

final _openInputDesktop = _user32
    .lookupFunction<_OpenInputDesktopC, _OpenInputDesktop>('OpenInputDesktop');
final _closeDesktop = _user32.lookupFunction<_CloseDesktopC, _CloseDesktop>(
  'CloseDesktop',
);

/// Session Windows verrouillée : le bureau de saisie n'est plus accessible.
bool winLocked() {
  try {
    final h = _openInputDesktop(0, 0, 0x100); // DESKTOP_SWITCHDESKTOP
    if (h == 0) return true;
    _closeDesktop(h);
    return false;
  } catch (_) {
    return false;
  }
}
