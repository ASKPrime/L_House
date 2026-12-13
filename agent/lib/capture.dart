// Capture d'un écran Windows (GDI StretchBlt, redimensionné par Windows)
// puis compression JPEG, pour le flux vidéo en direct.
import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:image/image.dart' as img;

import 'capture_mac.dart';
import 'jpeg_win.dart';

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

/// Agent en priorité basse hors prise en main : les jeux passent avant.
void lowerProcessPriority() => setProcessPriority(low: true);

void setProcessPriority({required bool low}) {
  try {
    final k = DynamicLibrary.open('kernel32.dll');
    final cur = k.lookupFunction<IntPtr Function(), int Function()>(
      'GetCurrentProcess',
    );
    final set = k
        .lookupFunction<Int32 Function(IntPtr, Uint32), int Function(int, int)>(
          'SetPriorityClass',
        );
    // BELOW_NORMAL_PRIORITY_CLASS / NORMAL_PRIORITY_CLASS
    set(cur(), low ? 0x4000 : 0x20);
  } catch (_) {}
}

/// Objets GDI ouverts par l'agent (une fuite les fait grimper).
int gdiObjectCount() {
  try {
    final k = DynamicLibrary.open('kernel32.dll');
    final cur = k.lookupFunction<IntPtr Function(), int Function()>(
      'GetCurrentProcess',
    );
    final f = _user32
        .lookupFunction<Uint32 Function(IntPtr, Uint32), int Function(int, int)>(
          'GetGuiResources',
        );
    return f(cur(), 0); // GR_GDIOBJECTS
  } catch (_) {
    return -1;
  }
}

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
  // GDI laisse l'alpha à 0 : on passe en RGB (sinon le JPEG sort tout blanc).
  final n = w * h;
  final rgb = Uint8List(n * 3);
  for (var i = 0, j = 0; i < n * 4; i += 4, j += 3) {
    rgb[j] = bgra[i + 2];
    rgb[j + 1] = bgra[i + 1];
    rgb[j + 2] = bgra[i];
  }
  final image = img.Image.fromBytes(
    width: w,
    height: h,
    bytes: rgb.buffer,
    numChannels: 3,
  );
  return img.encodeJpg(image, quality: quality, chroma: img.JpegChroma.yuv420);
}

bool _nativeOk = true;

// Capture par la carte graphique (lhcapture.dll, à côté de l'agent).
typedef _LhCaptureC =
    Int32 Function(
      Int32,
      Int32,
      Int32,
      Int32,
      Int32,
      Int32,
      Pointer<Pointer<Uint8>>,
      Pointer<Int32>,
    );
typedef _LhCapture =
    int Function(
      int,
      int,
      int,
      int,
      int,
      int,
      Pointer<Pointer<Uint8>>,
      Pointer<Int32>,
    );

final (_LhCapture, void Function(Pointer<Uint8>))? _gpu = () {
  if (!Platform.isWindows) return null;
  try {
    final dir = File(Platform.resolvedExecutable).parent.path;
    final lib = DynamicLibrary.open('$dir\\lhcapture.dll');
    return (
      lib.lookupFunction<_LhCaptureC, _LhCapture>('lh_capture'),
      lib.lookupFunction<
        Void Function(Pointer<Uint8>),
        void Function(Pointer<Uint8>)
      >('lh_free'),
    );
  } catch (_) {
    return null;
  }
}();

DateTime _gpuPausedUntil = DateTime(0);

/// JPEG via la carte graphique ; null si indisponible pour cette image
/// (écran tourné, verrouillage, pas encore d'image…) : GDI prend le relais.
Uint8List? _captureGpu(Rect r, int outWidth, int quality) {
  final gpu = _gpu;
  if (gpu == null || DateTime.now().isBefore(_gpuPausedUntil)) return null;
  return using((a) {
    final out = a<Pointer<Uint8>>();
    final len = a<Int32>();
    final rc = gpu.$1(
      r.x,
      r.y,
      r.width,
      r.height,
      outWidth,
      quality,
      out,
      len,
    );
    if (rc != 0) {
      // Échec réel : on réessaiera dans 2 s (sans coût entre-temps).
      if (rc == -1 || rc == -3) {
        _gpuPausedUntil = DateTime.now().add(const Duration(seconds: 2));
      }
      return null;
    }
    try {
      return Uint8List.fromList(out.value.asTypedList(len.value));
    } finally {
      gpu.$2(out.value);
    }
  });
}

/// Capture et compresse en une fois (appelé dans un isolate).
Uint8List captureJpeg(Rect r, int outWidth, int quality) {
  final gpu = _captureGpu(r, outWidth, quality);
  if (gpu != null) return gpu;
  if (_nativeOk) {
    try {
      final jpeg = _captureNative(r, outWidth, quality);
      if (jpeg != null) return jpeg;
    } catch (_) {}
    _nativeOk = false; // GDI+ absent : encodeur Dart (plus lent)
  }
  final (bgra, w, h) = captureBgra(r, outWidth);
  return encodeFrame(bgra, w, h, quality: quality);
}

Uint8List? _captureNative(Rect r, int outWidth, int quality) {
  final ow = outWidth.clamp(64, r.width);
  final oh = (r.height * ow / r.width).round();
  final screen = _getDC(0);
  final mem = _createDC(screen);
  final bmp = _createBmp(screen, ow, oh);
  final old = _select(mem, bmp);
  try {
    // Réduction rapide ; HALFTONE (plus joli) seulement si on réduit peu.
    _setStretch(mem, ow * 2 < r.width ? 3 : 4);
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
    );
    _select(mem, old);
    return jpegFromHbitmap(bmp, quality);
  } finally {
    _select(mem, old);
    _deleteObject(bmp);
    _deleteDC(mem);
    _releaseDC(0, screen);
  }
}

/// Isolate de capture réutilisé pour toutes les images d'un flux
/// (créer un isolate par image coûtait cher).
class CaptureWorker {
  final Isolate _isolate;
  final SendPort _send;
  final ReceivePort _recv;
  final StreamIterator<dynamic> _replies;
  CaptureWorker._(this._isolate, this._send, this._recv, this._replies);

  static Future<CaptureWorker> start() async {
    final recv = ReceivePort();
    final iso = await Isolate.spawn(_main, recv.sendPort);
    final replies = StreamIterator<dynamic>(recv);
    await replies.moveNext();
    return CaptureWorker._(iso, replies.current as SendPort, recv, replies);
  }

  Future<Uint8List> capture(Rect r, int width, int quality) async {
    _send.send([r.x, r.y, r.width, r.height, width, quality]);
    return _reply();
  }

  /// Mac : capture native de l'écran [displayId].
  Future<Uint8List> captureMac(int displayId, int width, int quality) async {
    _send.send(['mac', displayId, width, quality]);
    return _reply();
  }

  Future<Uint8List> _reply() async {
    await _replies.moveNext();
    final v = _replies.current;
    if (v is String) throw Exception(v);
    return (v as TransferableTypedData).materialize().asUint8List();
  }

  void close() {
    _recv.close();
    _isolate.kill(priority: Isolate.immediate);
  }

  static void _main(SendPort out) {
    if (!Platform.isMacOS) enableDpiAwareness();
    final inbox = ReceivePort();
    out.send(inbox.sendPort);
    inbox.listen((m) {
      final a = m as List;
      if (a.first == 'mac') {
        try {
          final jpeg = macCaptureNative(a[1] as int, a[2] as int, a[3] as int);
          out.send(
            jpeg == null
                ? 'Capture refusée : autorise « Enregistrement de l\'écran » pour L House.'
                : TransferableTypedData.fromList([jpeg]),
          );
        } catch (e) {
          out.send('$e');
        }
        return;
      }
      try {
        final jpeg = captureJpeg(
          Rect(a[0] as int, a[1] as int, a[2] as int, a[3] as int),
          a[4] as int,
          a[5] as int,
        );
        out.send(TransferableTypedData.fromList([jpeg]));
      } catch (e) {
        out.send('$e');
      }
    });
  }
}
