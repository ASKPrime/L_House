// Capture macOS native (CoreGraphics + ImageIO) : bien plus rapide que
// « screencapture » + « sips » (deux programmes lancés à chaque image).
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'mac.dart' show CGRect;

final _cg = DynamicLibrary.open(
  '/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics',
);
final _cf = DynamicLibrary.open(
  '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation',
);
final _io = DynamicLibrary.open(
  '/System/Library/Frameworks/ImageIO.framework/ImageIO',
);

typedef _P1 = Pointer Function(Pointer);
final _displayImage = _cg
    .lookupFunction<Pointer Function(Uint32), Pointer Function(int)>(
      'CGDisplayCreateImage',
    );
final _imgW = _cg.lookupFunction<Size Function(Pointer), int Function(Pointer)>(
  'CGImageGetWidth',
);
final _imgH = _cg.lookupFunction<Size Function(Pointer), int Function(Pointer)>(
  'CGImageGetHeight',
);
final _rgb = _cg.lookupFunction<Pointer Function(), Pointer Function()>(
  'CGColorSpaceCreateDeviceRGB',
);
final _bitmapCtx = _cg
    .lookupFunction<
      Pointer Function(Pointer, Size, Size, Size, Size, Pointer, Uint32),
      Pointer Function(Pointer, int, int, int, int, Pointer, int)
    >('CGBitmapContextCreate');
final _interp = _cg
    .lookupFunction<Void Function(Pointer, Int32), void Function(Pointer, int)>(
      'CGContextSetInterpolationQuality',
    );
final _draw = _cg
    .lookupFunction<
      Void Function(Pointer, CGRect, Pointer),
      void Function(Pointer, CGRect, Pointer)
    >('CGContextDrawImage');
final _ctxImage = _cg.lookupFunction<_P1, _P1>('CGBitmapContextCreateImage');
final _imgRelease = _cg
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>(
      'CGImageRelease',
    );
final _ctxRelease = _cg
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>(
      'CGContextRelease',
    );
final _csRelease = _cg
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>(
      'CGColorSpaceRelease',
    );
final _cfRelease = _cf
    .lookupFunction<Void Function(Pointer), void Function(Pointer)>(
      'CFRelease',
    );
final _dataCreate = _cf
    .lookupFunction<
      Pointer Function(Pointer, IntPtr),
      Pointer Function(Pointer, int)
    >('CFDataCreateMutable');
final _dataLen = _cf
    .lookupFunction<IntPtr Function(Pointer), int Function(Pointer)>(
      'CFDataGetLength',
    );
final _dataBytes = _cf
    .lookupFunction<
      Pointer<Uint8> Function(Pointer),
      Pointer<Uint8> Function(Pointer)
    >('CFDataGetBytePtr');
final _cfStr = _cf
    .lookupFunction<
      Pointer Function(Pointer, Pointer<Utf8>, Uint32),
      Pointer Function(Pointer, Pointer<Utf8>, int)
    >('CFStringCreateWithCString');
final _numCreate = _cf
    .lookupFunction<
      Pointer Function(Pointer, IntPtr, Pointer<Double>),
      Pointer Function(Pointer, int, Pointer<Double>)
    >('CFNumberCreate');
final _dictCreate = _cf
    .lookupFunction<
      Pointer Function(
        Pointer,
        Pointer<Pointer>,
        Pointer<Pointer>,
        IntPtr,
        Pointer,
        Pointer,
      ),
      Pointer Function(
        Pointer,
        Pointer<Pointer>,
        Pointer<Pointer>,
        int,
        Pointer,
        Pointer,
      )
    >('CFDictionaryCreate');
final _keyCallbacks = _cf.lookup<Void>('kCFTypeDictionaryKeyCallBacks');
final _valueCallbacks = _cf.lookup<Void>('kCFTypeDictionaryValueCallBacks');
final _qualityKey = _io.lookup<Pointer>(
  'kCGImageDestinationLossyCompressionQuality',
);
final _destCreate = _io
    .lookupFunction<
      Pointer Function(Pointer, Pointer, IntPtr, Pointer),
      Pointer Function(Pointer, Pointer, int, Pointer)
    >('CGImageDestinationCreateWithData');
final _destAdd = _io
    .lookupFunction<
      Void Function(Pointer, Pointer, Pointer),
      void Function(Pointer, Pointer, Pointer)
    >('CGImageDestinationAddImage');
final _destFinalize = _io
    .lookupFunction<Uint8 Function(Pointer), int Function(Pointer)>(
      'CGImageDestinationFinalize',
    );

/// JPEG de l'écran [displayId], réduit à [width] ; null si refusé
/// (autorisation « Enregistrement de l'écran » manquante).
Uint8List? macCaptureNative(int displayId, int width, int quality) {
  final full = _displayImage(displayId);
  if (full == nullptr) return null;
  Pointer ctx = nullptr, cs = nullptr, small = nullptr;
  Pointer data = nullptr, dest = nullptr, props = nullptr, num = nullptr;
  Pointer type = nullptr;
  try {
    final fw = _imgW(full), fh = _imgH(full);
    if (fw == 0) return null;
    final w = width.clamp(64, fw);
    final h = (fh * w / fw).round();
    cs = _rgb();
    // kCGImageAlphaNoneSkipLast
    ctx = _bitmapCtx(nullptr, w, h, 8, 0, cs, 5);
    if (ctx == nullptr) return null;
    _interp(ctx, w * 2 < fw ? 2 : 3); // basse qualité si forte réduction
    using((a) {
      final r = a<CGRect>();
      r.ref.origin.x = 0;
      r.ref.origin.y = 0;
      r.ref.size.width = w.toDouble();
      r.ref.size.height = h.toDouble();
      _draw(ctx, r.ref, full);
    });
    small = _ctxImage(ctx);
    if (small == nullptr) return null;
    data = _dataCreate(nullptr, 0);
    type = using(
      (a) =>
          _cfStr(nullptr, 'public.jpeg'.toNativeUtf8(allocator: a), 0x08000100),
    );
    dest = _destCreate(data, type, 1, nullptr);
    if (dest == nullptr) return null;
    using((a) {
      final q = a<Double>()..value = quality / 100;
      num = _numCreate(nullptr, 6, q); // kCFNumberFloat64Type
      final keys = a<Pointer>()..value = _qualityKey.value;
      final values = a<Pointer>()..value = num;
      props = _dictCreate(
        nullptr,
        keys,
        values,
        1,
        _keyCallbacks,
        _valueCallbacks,
      );
    });
    _destAdd(dest, small, props);
    if (_destFinalize(dest) == 0) return null;
    final len = _dataLen(data);
    return Uint8List.fromList(_dataBytes(data).asTypedList(len));
  } finally {
    for (final p in [props, num, dest, type, data]) {
      if (p != nullptr) _cfRelease(p);
    }
    if (small != nullptr) _imgRelease(small);
    if (ctx != nullptr) _ctxRelease(ctx);
    if (cs != nullptr) _csRelease(cs);
    _imgRelease(full);
  }
}

// ---------- Autorisations ----------

final _appServices = DynamicLibrary.open(
  '/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices',
);

/// Accessibilité accordée (souris/clavier à distance).
bool macCanControl() {
  try {
    return _appServices.lookupFunction<Uint8 Function(), int Function()>(
          'AXIsProcessTrusted',
        )() !=
        0;
  } catch (_) {
    return true;
  }
}

/// Enregistrement de l'écran accordé (image en direct).
bool macCanCapture() {
  try {
    return _cg.lookupFunction<Uint8 Function(), int Function()>(
          'CGPreflightScreenCaptureAccess',
        )() !=
        0;
  } catch (_) {
    return true;
  }
}

/// Demande les deux autorisations (fenêtres de macOS) si elles manquent.
void macRequestPermissions() {
  try {
    if (!macCanCapture()) {
      _cg.lookupFunction<Uint8 Function(), int Function()>(
        'CGRequestScreenCaptureAccess',
      )();
    }
  } catch (_) {}
  try {
    if (macCanControl()) return;
    final promptKey = _appServices.lookup<Pointer>(
      'kAXTrustedCheckOptionPrompt',
    );
    final trueValue = _cf.lookup<Pointer>('kCFBooleanTrue');
    final check = _appServices
        .lookupFunction<Uint8 Function(Pointer), int Function(Pointer)>(
          'AXIsProcessTrustedWithOptions',
        );
    using((a) {
      final keys = a<Pointer>()..value = promptKey.value;
      final values = a<Pointer>()..value = trueValue.value;
      final dict = _dictCreate(
        nullptr,
        keys,
        values,
        1,
        _keyCallbacks,
        _valueCallbacks,
      );
      check(dict);
      _cfRelease(dict);
    });
  } catch (_) {}
}
