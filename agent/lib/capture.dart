// Capture d'un écran Windows (GDI StretchBlt, redimensionné par Windows)
// puis compression JPEG, pour le flux vidéo en direct.
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:image/image.dart' as img;

typedef _GetDCC = IntPtr Function(IntPtr);
typedef _GetDC = int Function(int);
typedef _ReleaseDCC = Int32 Function(IntPtr, IntPtr);
typedef _ReleaseDC = int Function(int, int);
typedef _CreateCompatibleDCC = IntPtr Function(IntPtr);
typedef _CreateCompatibleDC = int Function(int);
typedef _CreateCompatibleBitmapC = IntPtr Function(IntPtr, Int32, Int32);
typedef _CreateCompatibleBitmap = int Function(int, int, int);
typedef _SelectObjectC = IntPtr Function(IntPtr, IntPtr);
typedef _SelectObject = int Function(int, int);
typedef _DeleteC = Int32 Function(IntPtr);
typedef _Delete = int Function(int);
typedef _SetStretchC = Int32 Function(IntPtr, Int32);
typedef _SetStretch = int Function(int, int);
typedef _StretchBltC =
    Int32 Function(
      IntPtr,
      Int32,
      Int32,
      Int32,
      Int32,
      IntPtr,
      Int32,
      Int32,
      Int32,
      Int32,
      Uint32,
    );
typedef _StretchBlt =
    int Function(int, int, int, int, int, int, int, int, int, int, int);
typedef _GetDIBitsC =
    Int32 Function(
      IntPtr,
      IntPtr,
      Uint32,
      Uint32,
      Pointer<Uint8>,
      Pointer<Uint8>,
      Uint32,
    );
typedef _GetDIBits =
    int Function(int, int, int, int, Pointer<Uint8>, Pointer<Uint8>, int);
typedef _DpiC = Int32 Function(IntPtr);
typedef _Dpi = int Function(int);

final _user32 = DynamicLibrary.open('user32.dll');
final _gdi32 = DynamicLibrary.open('gdi32.dll');
final _getDC = _user32.lookupFunction<_GetDCC, _GetDC>('GetDC');
final _releaseDC = _user32.lookupFunction<_ReleaseDCC, _ReleaseDC>('ReleaseDC');
final _createDC = _gdi32
    .lookupFunction<_CreateCompatibleDCC, _CreateCompatibleDC>(
      'CreateCompatibleDC',
    );
final _createBmp = _gdi32
    .lookupFunction<_CreateCompatibleBitmapC, _CreateCompatibleBitmap>(
      'CreateCompatibleBitmap',
    );
final _select = _gdi32.lookupFunction<_SelectObjectC, _SelectObject>(
  'SelectObject',
);
final _deleteObject = _gdi32.lookupFunction<_DeleteC, _Delete>('DeleteObject');
final _deleteDC = _gdi32.lookupFunction<_DeleteC, _Delete>('DeleteDC');
final _setStretch = _gdi32.lookupFunction<_SetStretchC, _SetStretch>(
  'SetStretchBltMode',
);
final _stretchBlt = _gdi32.lookupFunction<_StretchBltC, _StretchBlt>(
  'StretchBlt',
);
final _getDIBits = _gdi32.lookupFunction<_GetDIBitsC, _GetDIBits>('GetDIBits');

/// Coordonnées en pixels physiques : à appeler une fois au démarrage.
void enableDpiAwareness() {
  try {
    final f = _user32.lookupFunction<_DpiC, _Dpi>(
      'SetProcessDpiAwarenessContext',
    );
    f(-4); // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2
  } catch (_) {}
}

class Rect {
  final int x, y, width, height;
  const Rect(this.x, this.y, this.width, this.height);
}

/// Capture [r] (coordonnées du bureau virtuel) en BGRA, réduit à [outWidth].
(Uint8List, int, int) captureBgra(Rect r, int outWidth) {
  final ow = outWidth.clamp(64, r.width);
  final oh = (r.height * ow / r.width).round();
  final screen = _getDC(0);
  final mem = _createDC(screen);
  final bmp = _createBmp(screen, ow, oh);
  final old = _select(mem, bmp);
  try {
    _setStretch(mem, 4); // HALFTONE : réduction de bonne qualité
    _stretchBlt(
      mem,
      0,
      0,
      ow,
      oh,
      screen,
      r.x,
      r.y,
      r.width,
      r.height,
      0x00CC0020,
    ); // SRCCOPY (sans CAPTUREBLT, qui fait clignoter le curseur)
    return using((arena) {
      final info = arena<Uint8>(40);
      final bd = ByteData.sublistView(info.asTypedList(40));
      bd.setUint32(0, 40, Endian.little); // biSize
      bd.setInt32(4, ow, Endian.little);
      bd.setInt32(8, -oh, Endian.little); // de haut en bas
      bd.setUint16(12, 1, Endian.little); // biPlanes
      bd.setUint16(14, 32, Endian.little); // biBitCount
      final size = ow * oh * 4;
      final buf = arena<Uint8>(size);
      _select(
        mem,
        old,
      ); // le bitmap ne doit pas être sélectionné pour GetDIBits
      _getDIBits(mem, bmp, 0, oh, buf, info, 0);
      return (Uint8List.fromList(buf.asTypedList(size)), ow, oh);
    });
  } finally {
    _select(mem, old);
    _deleteObject(bmp);
    _deleteDC(mem);
    _releaseDC(0, screen);
  }
}

Uint8List encodeFrame(Uint8List bgra, int w, int h, {int quality = 65}) {
  final image = img.Image.fromBytes(
    width: w,
    height: h,
    bytes: bgra.buffer,
    numChannels: 4,
    order: img.ChannelOrder.bgra,
  );
  return img.encodeJpg(image, quality: quality, chroma: img.JpegChroma.yuv420);
}

/// Capture et compresse en une fois (appelé dans un isolate).
Uint8List captureJpeg(Rect r, int outWidth, int quality) {
  final (bgra, w, h) = captureBgra(r, outWidth);
  return encodeFrame(bgra, w, h, quality: quality);
}
