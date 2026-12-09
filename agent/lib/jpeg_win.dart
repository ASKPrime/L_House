// Compression JPEG native de Windows (GDI+), bien plus rapide que l'encodeur
// Dart : l'image est prise directement dans le bitmap GDI de la capture.
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

final _gdip = DynamicLibrary.open('gdiplus.dll');
final _ole = DynamicLibrary.open('ole32.dll');
final _kernel = DynamicLibrary.open('kernel32.dll');

final _startup = _gdip
    .lookupFunction<
      Int32 Function(Pointer<IntPtr>, Pointer<Uint8>, Pointer<Void>),
      int Function(Pointer<IntPtr>, Pointer<Uint8>, Pointer<Void>)
    >('GdiplusStartup');
final _fromHbitmap = _gdip
    .lookupFunction<
      Int32 Function(IntPtr, IntPtr, Pointer<IntPtr>),
      int Function(int, int, Pointer<IntPtr>)
    >('GdipCreateBitmapFromHBITMAP');
final _save = _gdip
    .lookupFunction<
      Int32 Function(IntPtr, Pointer<Void>, Pointer<Uint8>, Pointer<Uint8>),
      int Function(int, Pointer<Void>, Pointer<Uint8>, Pointer<Uint8>)
    >('GdipSaveImageToStream');
final _dispose = _gdip
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>(
      'GdipDisposeImage',
    );
final _createStream = _ole
    .lookupFunction<
      Int32 Function(IntPtr, Int32, Pointer<Pointer<Void>>),
      int Function(int, int, Pointer<Pointer<Void>>)
    >('CreateStreamOnHGlobal');
final _hglobalOf = _ole
    .lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<IntPtr>),
      int Function(Pointer<Void>, Pointer<IntPtr>)
    >('GetHGlobalFromStream');
final _lock = _kernel
    .lookupFunction<
      Pointer<Uint8> Function(IntPtr),
      Pointer<Uint8> Function(int)
    >('GlobalLock');
final _unlock = _kernel
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>('GlobalUnlock');

typedef _SeekC = Int32 Function(Pointer<Void>, Int64, Uint32, Pointer<Uint64>);
typedef _Seek = int Function(Pointer<Void>, int, int, Pointer<Uint64>);
typedef _ReleaseC = Uint32 Function(Pointer<Void>);
typedef _Release = int Function(Pointer<Void>);

bool _started = false;

void _writeGuid(ByteData d, int at, String g) {
  final h = g.replaceAll('-', '');
  d.setUint32(at, int.parse(h.substring(0, 8), radix: 16), Endian.little);
  d.setUint16(at + 4, int.parse(h.substring(8, 12), radix: 16), Endian.little);
  d.setUint16(at + 6, int.parse(h.substring(12, 16), radix: 16), Endian.little);
  for (var i = 0; i < 8; i++) {
    d.setUint8(
      at + 8 + i,
      int.parse(h.substring(16 + i * 2, 18 + i * 2), radix: 16),
    );
  }
}

/// JPEG du bitmap GDI [hbitmap] ; null si GDI+ n'est pas disponible.
Uint8List? jpegFromHbitmap(int hbitmap, int quality) {
  return using((a) {
    if (!_started) {
      final input = a<Uint8>(24);
      input.asTypedList(24).fillRange(0, 24, 0);
      ByteData.sublistView(
        input.asTypedList(24),
      ).setUint32(0, 1, Endian.little);
      final token = a<IntPtr>();
      if (_startup(token, input, nullptr) != 0) return null;
      _started = true;
    }
    final bmp = a<IntPtr>();
    if (_fromHbitmap(hbitmap, 0, bmp) != 0) return null;
    final streamOut = a<Pointer<Void>>();
    if (_createStream(0, 1, streamOut) != 0) {
      _dispose(bmp.value);
      return null;
    }
    final stream = streamOut.value;
    final vtbl = stream
        .cast<Pointer<Pointer<NativeFunction<Void Function()>>>>()
        .value;
    final release = vtbl[2]
        .cast<NativeFunction<_ReleaseC>>()
        .asFunction<_Release>();
    final seek = vtbl[5].cast<NativeFunction<_SeekC>>().asFunction<_Seek>();
    try {
      final clsid = a<Uint8>(16);
      _writeGuid(
        ByteData.sublistView(clsid.asTypedList(16)),
        0,
        '557cf401-1a04-11d3-9a73-0000f81ef32e',
      ); // encodeur JPEG
      // EncoderParameters { Count; EncoderParameter { GUID; ULONG n; ULONG type; void* value } }
      final params = a<Uint8>(40);
      final q = a<Uint32>()..value = quality;
      final pd = ByteData.sublistView(params.asTypedList(40));
      pd.setUint32(0, 1, Endian.little);
      _writeGuid(pd, 8, '1d5be4b5-fa4a-452d-9cdd-5db35105e7eb'); // qualité
      pd.setUint32(24, 1, Endian.little);
      pd.setUint32(28, 4, Endian.little); // EncoderParameterValueTypeLong
      pd.setUint64(32, q.address, Endian.little);
      if (_save(bmp.value, stream, clsid, params) != 0) return null;
      final pos = a<Uint64>();
      seek(stream, 0, 1, pos); // STREAM_SEEK_CUR : taille écrite
      final hg = a<IntPtr>();
      if (_hglobalOf(stream, hg) != 0) return null;
      final p = _lock(hg.value);
      if (p == nullptr) return null;
      final out = Uint8List.fromList(p.asTypedList(pos.value));
      _unlock(hg.value);
      return out;
    } finally {
      release(stream);
      _dispose(bmp.value);
    }
  });
}
