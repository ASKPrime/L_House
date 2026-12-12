// Gestion des écrans Windows via l'API « CCD » (QueryDisplayConfig /
// SetDisplayConfig) et ChangeDisplaySettingsEx pour la résolution.
// Les structures sont manipulées comme des tampons d'octets avec des
// décalages documentés, pour ne dépendre d'aucune liaison externe.
import 'dart:ffi';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

const _pathSize = 72; // sizeof(DISPLAYCONFIG_PATH_INFO)
const _modeSize = 64; // sizeof(DISPLAYCONFIG_MODE_INFO)
const _devModeSize = 220; // sizeof(DEVMODEW)

const qdcAllPaths = 0x1;
const qdcOnlyActivePaths = 0x2;
const sdcApply = 0x80;
const sdcUseSuppliedDisplayConfig = 0x20;
const sdcSaveToDatabase = 0x200;
const sdcAllowChanges = 0x400;
const pathActive = 0x1;
const modeIdxInvalid = 0xffffffff;

typedef _GetSizesC = Int32 Function(Uint32, Pointer<Uint32>, Pointer<Uint32>);
typedef _GetSizes = int Function(int, Pointer<Uint32>, Pointer<Uint32>);
typedef _QueryC =
    Int32 Function(
      Uint32,
      Pointer<Uint32>,
      Pointer<Uint8>,
      Pointer<Uint32>,
      Pointer<Uint8>,
      Pointer<Void>,
    );
typedef _Query =
    int Function(
      int,
      Pointer<Uint32>,
      Pointer<Uint8>,
      Pointer<Uint32>,
      Pointer<Uint8>,
      Pointer<Void>,
    );
typedef _SetC =
    Int32 Function(Uint32, Pointer<Uint8>, Uint32, Pointer<Uint8>, Uint32);
typedef _Set = int Function(int, Pointer<Uint8>, int, Pointer<Uint8>, int);
typedef _InfoC = Int32 Function(Pointer<Uint8>);
typedef _Info = int Function(Pointer<Uint8>);
typedef _EnumSettingsC = Int32 Function(Pointer<Utf16>, Uint32, Pointer<Uint8>);
typedef _EnumSettings = int Function(Pointer<Utf16>, int, Pointer<Uint8>);
typedef _ChangeC =
    Int32 Function(
      Pointer<Utf16>,
      Pointer<Uint8>,
      Pointer<Void>,
      Uint32,
      Pointer<Void>,
    );
typedef _Change =
    int Function(
      Pointer<Utf16>,
      Pointer<Uint8>,
      Pointer<Void>,
      int,
      Pointer<Void>,
    );

class _User32 {
  final DynamicLibrary lib = DynamicLibrary.open('user32.dll');
  late final getSizes = lib.lookupFunction<_GetSizesC, _GetSizes>(
    'GetDisplayConfigBufferSizes',
  );
  late final query = lib.lookupFunction<_QueryC, _Query>('QueryDisplayConfig');
  late final set = lib.lookupFunction<_SetC, _Set>('SetDisplayConfig');
  late final info = lib.lookupFunction<_InfoC, _Info>(
    'DisplayConfigGetDeviceInfo',
  );
  late final enumSettings = lib.lookupFunction<_EnumSettingsC, _EnumSettings>(
    'EnumDisplaySettingsW',
  );
  late final change = lib.lookupFunction<_ChangeC, _Change>(
    'ChangeDisplaySettingsExW',
  );
}

final _u = _User32();

class DisplayException implements Exception {
  final String message;
  DisplayException(this.message);
  @override
  String toString() => message;
}

/// Copie de la configuration renvoyée par QueryDisplayConfig.
class DisplayConfig {
  final List<Uint8List> paths;
  final Uint8List modes;
  final int modeCount;
  DisplayConfig(this.paths, this.modes, this.modeCount);

  static DisplayConfig query(int flags) {
    return using((arena) {
      final np = arena<Uint32>();
      final nm = arena<Uint32>();
      for (var attempt = 0; attempt < 3; attempt++) {
        var r = _u.getSizes(flags, np, nm);
        if (r != 0) throw DisplayException('GetDisplayConfigBufferSizes: $r');
        final p = arena<Uint8>(np.value * _pathSize);
        final m = arena<Uint8>(nm.value * _modeSize);
        r = _u.query(flags, np, p, nm, m, nullptr);
        if (r == 122) {
          continue; // ERROR_INSUFFICIENT_BUFFER : la config a changé
        }
        if (r != 0) throw DisplayException('QueryDisplayConfig: $r');
        final paths = [
          for (var i = 0; i < np.value; i++)
            Uint8List.fromList(
              p
                  .asTypedList(np.value * _pathSize)
                  .sublist(i * _pathSize, (i + 1) * _pathSize),
            ),
        ];
        return DisplayConfig(
          paths,
          Uint8List.fromList(m.asTypedList(nm.value * _modeSize)),
          nm.value,
        );
      }
      throw DisplayException('Configuration des écrans instable');
    });
  }

  static int apply(
    List<Uint8List> paths,
    Uint8List modes,
    int modeCount,
    int flags,
  ) {
    return using((arena) {
      final p = arena<Uint8>(paths.length * _pathSize);
      for (var i = 0; i < paths.length; i++) {
        p
            .asTypedList(paths.length * _pathSize)
            .setRange(i * _pathSize, (i + 1) * _pathSize, paths[i]);
      }
      final m = modeCount == 0 ? nullptr : arena<Uint8>(modeCount * _modeSize);
      if (modeCount > 0) m.asTypedList(modeCount * _modeSize).setAll(0, modes);
      return _u.set(paths.length, p, modeCount, m, flags);
    });
  }
}

/// Lecture des champs d'un DISPLAYCONFIG_PATH_INFO.
extension PathFields on Uint8List {
  ByteData get _b => ByteData.sublistView(this);
  int get srcAdapterLow => _b.getUint32(0, Endian.little);
  int get srcAdapterHigh => _b.getInt32(4, Endian.little);
  int get sourceId => _b.getUint32(8, Endian.little);
  int get sourceModeIdx => _b.getUint32(12, Endian.little);
  set sourceModeIdx(int v) => _b.setUint32(12, v, Endian.little);
  int get tgtAdapterLow => _b.getUint32(20, Endian.little);
  int get tgtAdapterHigh => _b.getInt32(24, Endian.little);
  int get targetId => _b.getUint32(28, Endian.little);
  set targetModeIdx(int v) => _b.setUint32(32, v, Endian.little);
  int get outputTechnology => _b.getUint32(36, Endian.little);
  bool get targetAvailable => _b.getInt32(60, Endian.little) != 0;
  int get flags => _b.getUint32(68, Endian.little);
  set flags(int v) => _b.setUint32(68, v, Endian.little);
  bool get isActive => flags & pathActive != 0;
  String get targetKey => '${tgtAdapterHigh}_${tgtAdapterLow}_$targetId';
  String get sourceKey => '${srcAdapterHigh}_${srcAdapterLow}_$sourceId';
}

String _readWide(Pointer<Uint8> base, int offset, int maxChars) {
  final p = (base + offset).cast<Uint16>();
  final chars = <int>[];
  for (var i = 0; i < maxChars; i++) {
    final c = p[i];
    if (c == 0) break;
    chars.add(c);
  }
  return String.fromCharCodes(chars);
}

typedef _RegGetValueC =
    Int32 Function(
      IntPtr,
      Pointer<Utf16>,
      Pointer<Utf16>,
      Uint32,
      Pointer<Uint32>,
      Pointer<Uint8>,
      Pointer<Uint32>,
    );
typedef _RegGetValue =
    int Function(
      int,
      Pointer<Utf16>,
      Pointer<Utf16>,
      int,
      Pointer<Uint32>,
      Pointer<Uint8>,
      Pointer<Uint32>,
    );

final _regGetValue = DynamicLibrary.open(
  'advapi32.dll',
).lookupFunction<_RegGetValueC, _RegGetValue>('RegGetValueW');

/// Chemin du moniteur (\\?\DISPLAY#GSM5B7F#5&…&UID4352#{…}).
String targetDevicePath(Uint8List path) {
  return using((arena) {
    const size = 420;
    final b = arena<Uint8>(size);
    final d = ByteData.sublistView(b.asTypedList(size));
    d.setUint32(0, 2, Endian.little);
    d.setUint32(4, size, Endian.little);
    d.setUint32(8, path.tgtAdapterLow, Endian.little);
    d.setInt32(12, path.tgtAdapterHigh, Endian.little);
    d.setUint32(16, path.targetId, Endian.little);
    if (_u.info(b) != 0) return '';
    return _readWide(b, 164, 128); // monitorDevicePath
  });
}

/// Diagonale de l'écran en pouces, lue dans son EDID (null si inconnue).
int? screenInches(String devicePath) {
  final parts = devicePath.split('#');
  if (parts.length < 3) return null;
  final key =
      'SYSTEM\\CurrentControlSet\\Enum\\DISPLAY\\${parts[1]}\\${parts[2]}\\Device Parameters';
  return using((arena) {
    final buf = arena<Uint8>(512);
    final len = arena<Uint32>()..value = 512;
    final r = _regGetValue(
      -2147483646, // HKEY_LOCAL_MACHINE
      key.toNativeUtf16(allocator: arena),
      'EDID'.toNativeUtf16(allocator: arena),
      0x8, // RRF_RT_REG_BINARY
      nullptr,
      buf,
      len,
    );
    if (r != 0 || len.value < 128) return null;
    final e = buf.asTypedList(len.value);
    // Descripteur de synchronisation détaillé (millimètres), sinon centimètres.
    var w = e[66] | ((e[68] & 0xF0) << 4);
    var h = e[67] | ((e[68] & 0x0F) << 8);
    if (w < 100 || h < 50) {
      w = e[21] * 10;
      h = e[22] * 10;
    }
    if (w == 0 || h == 0) return null;
    final inches = sqrt(w * w + h * h) / 25.4;
    return inches.round();
  });
}

String targetName(Uint8List path) {
  return using((arena) {
    const size = 420;
    final b = arena<Uint8>(size);
    final d = ByteData.sublistView(b.asTypedList(size));
    d.setUint32(
      0,
      2,
      Endian.little,
    ); // DISPLAYCONFIG_DEVICE_INFO_GET_TARGET_NAME
    d.setUint32(4, size, Endian.little);
    d.setUint32(8, path.tgtAdapterLow, Endian.little);
    d.setInt32(12, path.tgtAdapterHigh, Endian.little);
    d.setUint32(16, path.targetId, Endian.little);
    if (_u.info(b) != 0) return 'Écran ${path.targetId}';
    final name = _readWide(b, 36, 64); // monitorFriendlyDeviceName
    return name.isEmpty ? 'Écran ${path.targetId}' : name;
  });
}

String sourceGdiName(Uint8List path) {
  return using((arena) {
    const size = 84;
    final b = arena<Uint8>(size);
    final d = ByteData.sublistView(b.asTypedList(size));
    d.setUint32(
      0,
      1,
      Endian.little,
    ); // DISPLAYCONFIG_DEVICE_INFO_GET_SOURCE_NAME
    d.setUint32(4, size, Endian.little);
    d.setUint32(8, path.srcAdapterLow, Endian.little);
    d.setInt32(12, path.srcAdapterHigh, Endian.little);
    d.setUint32(16, path.sourceId, Endian.little);
    if (_u.info(b) != 0) return '';
    return _readWide(b, 20, 32);
  });
}

class DisplayMode {
  final int width, height, hz;
  DisplayMode(this.width, this.height, this.hz);
  Map<String, int> toJson() => {'width': width, 'height': height, 'hz': hz};
}

class DevMode {
  final int width, height, hz, x, y;
  DevMode(this.width, this.height, this.hz, this.x, this.y);
}

DevMode? _readDevMode(Pointer<Uint8> b) {
  final d = ByteData.sublistView(b.asTypedList(_devModeSize));
  return DevMode(
    d.getUint32(172, Endian.little),
    d.getUint32(176, Endian.little),
    d.getUint32(184, Endian.little),
    d.getInt32(76, Endian.little),
    d.getInt32(80, Endian.little),
  );
}

DevMode? currentMode(String gdi) {
  return using((arena) {
    final name = gdi.toNativeUtf16(allocator: arena);
    final b = arena<Uint8>(_devModeSize);
    ByteData.sublistView(
      b.asTypedList(_devModeSize),
    ).setUint16(68, _devModeSize, Endian.little);
    if (_u.enumSettings(name, 0xffffffff, b) == 0) {
      return null; // ENUM_CURRENT_SETTINGS
    }
    return _readDevMode(b);
  });
}

List<DisplayMode> availableModes(String gdi) {
  return using((arena) {
    final name = gdi.toNativeUtf16(allocator: arena);
    final b = arena<Uint8>(_devModeSize);
    final seen = <String>{};
    final out = <DisplayMode>[];
    for (var i = 0; i < 1000; i++) {
      ByteData.sublistView(
        b.asTypedList(_devModeSize),
      ).setUint16(68, _devModeSize, Endian.little);
      if (_u.enumSettings(name, i, b) == 0) break;
      final m = _readDevMode(b)!;
      final bpp = ByteData.sublistView(
        b.asTypedList(_devModeSize),
      ).getUint32(168, Endian.little);
      final flags = ByteData.sublistView(
        b.asTypedList(_devModeSize),
      ).getUint32(180, Endian.little);
      // Modes entrelacés : listés par certains écrans, ils font scintiller.
      if (bpp != 32 || m.width < 800 || flags & 0x2 != 0) continue;
      if (seen.add('${m.width}x${m.height}@${m.hz}')) {
        out.add(DisplayMode(m.width, m.height, m.hz));
      }
    }
    out.sort(
      (a, b) => b.width * b.height != a.width * a.height
          ? b.width * b.height - a.width * a.height
          : b.hz - a.hz,
    );
    return out;
  });
}

class DisplayInfo {
  final String id;
  final String name;
  final bool active;
  final bool primary;
  final int outputTechnology;
  final String gdi;
  final DevMode? mode;
  final List<DisplayMode> modes;
  final int? inches;
  DisplayInfo(
    this.id,
    this.name,
    this.active,
    this.primary,
    this.outputTechnology,
    this.gdi,
    this.mode,
    this.modes, [
    this.inches,
  ]);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'active': active,
    'primary': primary,
    'connection': switch (outputTechnology) {
      5 => 'HDMI',
      10 || 11 => 'DisplayPort',
      4 => 'DVI',
      0 => 'VGA',
      0x80000000 => 'Interne',
      _ => 'Autre',
    },
    if (mode != null) 'width': mode!.width,
    if (mode != null) 'height': mode!.height,
    if (mode != null) 'hz': mode!.hz,
    if (mode != null) 'x': mode!.x,
    if (mode != null) 'y': mode!.y,
    'modes': modes.map((m) => m.toJson()).toList(),
    if (inches != null) 'inches': inches,
  };
}

// Modes et diagonale changent rarement : les relire à chaque actualisation
// interrogeait le pilote graphique et pouvait faire saccader les jeux.
final _modesCache = <String, (String, List<DisplayMode>, DateTime)>{};
final _inchesCache = <String, int?>{};

List<DisplayMode> _cachedModes(String key, String gdi) {
  final c = _modesCache[key];
  if (c != null &&
      c.$1 == gdi &&
      DateTime.now().difference(c.$3) < const Duration(minutes: 10)) {
    return c.$2;
  }
  final m = availableModes(gdi);
  _modesCache[key] = (gdi, m, DateTime.now());
  return m;
}

int? _cachedInches(String key, Uint8List ref) =>
    _inchesCache.containsKey(key)
    ? _inchesCache[key]
    : (_inchesCache[key] = _inches(ref));

/// À appeler après un changement d'écrans (résolution, activation…).
void forgetDisplayCache() => _modesCache.clear();

/// Tous les écrans branchés (actifs ou non).
List<DisplayInfo> listDisplays({bool details = true}) {
  final cfg = DisplayConfig.query(qdcAllPaths);
  final byTarget = <String, List<Uint8List>>{};
  for (final p in cfg.paths) {
    if (!p.targetAvailable) continue;
    byTarget.putIfAbsent(p.targetKey, () => []).add(p);
  }
  final out = <DisplayInfo>[];
  for (final entry in byTarget.entries) {
    final active = entry.value.where((p) => p.isActive).firstOrNull;
    final ref = active ?? entry.value.first;
    final gdi = active == null ? '' : sourceGdiName(active);
    final mode = gdi.isEmpty ? null : currentMode(gdi);
    out.add(
      DisplayInfo(
        entry.key,
        targetName(ref),
        active != null,
        mode != null && mode.x == 0 && mode.y == 0,
        ref.outputTechnology,
        gdi,
        mode,
        gdi.isEmpty || !details ? const [] : _cachedModes(entry.key, gdi),
        details ? _cachedInches(entry.key, ref) : null,
      ),
    );
  }
  out.sort((a, b) => a.name.compareTo(b.name));
  return out;
}

int? _inches(Uint8List path) {
  try {
    return screenInches(targetDevicePath(path));
  } catch (_) {
    return null;
  }
}

const _applyFlags =
    sdcApply |
    sdcUseSuppliedDisplayConfig |
    sdcAllowChanges |
    sdcSaveToDatabase;

/// Applique [paths] ; si Windows refuse (ex. erreur 87 en sortie de
/// duplication), réessaie en le laissant choisir les modes, puis la
/// disposition enregistrée.
int _applySafe(List<Uint8List> paths, DisplayConfig cfg) {
  var r = DisplayConfig.apply(paths, cfg.modes, cfg.modeCount, _applyFlags);
  if (r == 0) return 0;
  final loose = [
    for (final p in paths)
      Uint8List.fromList(p)
        ..sourceModeIdx = modeIdxInvalid
        ..targetModeIdx = modeIdxInvalid,
  ];
  r = DisplayConfig.apply(loose, cfg.modes, cfg.modeCount, _applyFlags);
  if (r == 0) return 0;
  // SDC_APPLY | SDC_TOPOLOGY_SUPPLIED | SDC_ALLOW_PATH_ORDER_CHANGES
  r = DisplayConfig.apply(loose, Uint8List(0), 0, 0x80 | 0x10 | 0x2000);
  return r;
}

void setDisplayActive(String id, bool enable) {
  forgetDisplayCache();
  final cfg = DisplayConfig.query(qdcAllPaths);
  final active = cfg.paths.where((p) => p.isActive).toList();
  if (!enable) {
    final rest = active.where((p) => p.targetKey != id).toList();
    if (rest.length == active.length) return; // déjà éteint
    if (rest.isEmpty) {
      throw DisplayException('Impossible de désactiver le dernier écran');
    }
    final r = _applySafe(rest, cfg);
    if (r != 0) throw DisplayException('Windows refuse ce changement ($r)');
    return;
  }
  if (active.any((p) => p.targetKey == id)) return; // déjà allumé
  final usedSources = active.map((p) => p.sourceKey).toSet();
  final candidate = cfg.paths
      .where(
        (p) =>
            p.targetKey == id &&
            p.targetAvailable &&
            !usedSources.contains(p.sourceKey),
      )
      .firstOrNull;
  if (candidate == null) {
    throw DisplayException('Écran introuvable ou carte graphique saturée');
  }
  final path = Uint8List.fromList(candidate)
    ..flags = pathActive
    ..sourceModeIdx = modeIdxInvalid
    ..targetModeIdx = modeIdxInvalid;
  final r = _applySafe([...active, path], cfg);
  if (r != 0) throw DisplayException('Windows refuse ce changement ($r)');
}

void setResolution(String id, int width, int height, int hz) {
  forgetDisplayCache();
  final d = listDisplays().where((d) => d.id == id).firstOrNull;
  if (d == null || !d.active) throw DisplayException('Écran inactif');
  using((arena) {
    final name = d.gdi.toNativeUtf16(allocator: arena);
    final b = arena<Uint8>(_devModeSize);
    final bd = ByteData.sublistView(b.asTypedList(_devModeSize));
    bd.setUint16(68, _devModeSize, Endian.little);
    if (_u.enumSettings(name, 0xffffffff, b) == 0) {
      throw DisplayException('Mode actuel illisible');
    }
    bd.setUint32(172, width, Endian.little);
    bd.setUint32(176, height, Endian.little);
    var fields = 0x80000 | 0x100000; // DM_PELSWIDTH | DM_PELSHEIGHT
    if (hz > 0) {
      bd.setUint32(184, hz, Endian.little);
      fields |= 0x400000; // DM_DISPLAYFREQUENCY
    }
    bd.setUint32(72, fields, Endian.little);
    final r = _u.change(name, b, nullptr, 0x1, nullptr); // CDS_UPDATEREGISTRY
    if (r != 0) throw DisplayException('Résolution refusée par Windows ($r)');
  });
}

/// Duplique l'écran [ofId] sur l'écran [id] (ex. le 27" sur la TV).
void cloneDisplay(String id, String ofId) {
  forgetDisplayCache();
  final cfg = DisplayConfig.query(qdcAllPaths);
  final active = cfg.paths.where((p) => p.isActive).toList();
  final of = active.where((p) => p.targetKey == ofId).firstOrNull;
  if (of == null) throw DisplayException('Écran principal éteint');
  final current = active.where((p) => p.targetKey == id).firstOrNull;
  if (current != null && current.sourceKey == of.sourceKey) return; // déjà
  final rest = active.where((p) => p.targetKey != id).toList();
  final candidate = cfg.paths
      .where(
        (p) =>
            p.targetKey == id &&
            p.targetAvailable &&
            p.sourceKey == of.sourceKey,
      )
      .firstOrNull;
  if (candidate == null) {
    throw DisplayException('Duplication impossible sur cet écran');
  }
  var path = Uint8List.fromList(candidate)
    ..flags = pathActive
    ..sourceModeIdx = of.sourceModeIdx
    ..targetModeIdx = modeIdxInvalid;
  var r = DisplayConfig.apply(
    [...rest, path],
    cfg.modes,
    cfg.modeCount,
    _applyFlags,
  );
  if (r == 0) return;
  // Second essai : Windows choisit lui-même tous les modes.
  final loose = [
    for (final p in rest)
      Uint8List.fromList(p)
        ..sourceModeIdx = modeIdxInvalid
        ..targetModeIdx = modeIdxInvalid,
    path..sourceModeIdx = modeIdxInvalid,
  ];
  r = DisplayConfig.apply(loose, cfg.modes, cfg.modeCount, _applyFlags);
  if (r != 0) throw DisplayException('Duplication refusée par Windows ($r)');
}

/// Disposition « bureau » : [mainId] principal en (0, 0), [leftId] collé à
/// sa gauche et centré verticalement.
void arrangeDesk(String mainId, String leftId) {
  forgetDisplayCache();
  final list = listDisplays(details: false);
  final main = list.where((d) => d.id == mainId).firstOrNull;
  final left = list.where((d) => d.id == leftId).firstOrNull;
  if (main?.mode == null || left?.mode == null) return;
  final mw = main!.mode!, lw = left!.mode!;
  // Le 24" repasse en portrait : largeur et hauteur échangées s'il est en
  // paysage.
  final leftW = lw.width > lw.height ? lw.height : lw.width;
  final leftH = lw.width > lw.height ? lw.width : lw.height;

  void place(
    DisplayInfo d,
    int x,
    int y,
    bool primary, {
    bool portrait = false,
  }) {
    using((arena) {
      final name = d.gdi.toNativeUtf16(allocator: arena);
      final b = arena<Uint8>(_devModeSize);
      final bd = ByteData.sublistView(b.asTypedList(_devModeSize));
      bd.setUint16(68, _devModeSize, Endian.little);
      if (_u.enumSettings(name, 0xffffffff, b) == 0) return;
      var fields = 0x20; // DM_POSITION
      bd.setInt32(76, x, Endian.little);
      bd.setInt32(80, y, Endian.little);
      if (portrait) {
        final orientation = bd.getUint32(84, Endian.little);
        final w = bd.getUint32(172, Endian.little);
        final h = bd.getUint32(176, Endian.little);
        if (orientation == 0 || orientation == 2 || w > h) {
          bd.setUint32(84, 1, Endian.little); // DMDO_90 (portrait)
          if (w > h) {
            bd.setUint32(172, h, Endian.little);
            bd.setUint32(176, w, Endian.little);
          }
          // DM_DISPLAYORIENTATION | DM_PELSWIDTH | DM_PELSHEIGHT
          fields |= 0x80 | 0x80000 | 0x100000;
        }
      }
      bd.setUint32(72, fields, Endian.little);
      // CDS_UPDATEREGISTRY | CDS_NORESET (| CDS_SET_PRIMARY)
      _u.change(
        name,
        b,
        nullptr,
        0x1 | 0x10000000 | (primary ? 0x10 : 0),
        nullptr,
      );
    });
  }

  place(main, 0, 0, true);
  place(left, -leftW, ((mw.height - leftH) / 2).round(), false, portrait: true);
  _u.change(nullptr, nullptr, nullptr, 0, nullptr); // applique le tout
}

/// Met chaque écran allumé à sa fréquence maximale pour sa résolution
/// actuelle (144 Hz pour le 27" et le 24", 120 Hz pour la TV…). Renvoie les
/// changements faits, ex. ["DISPLAY1 60→144"].
List<String> maxRefreshAll([Map<String, int> caps = const {}]) {
  final done = <String>[];
  final seen = <String>{};
  for (final d in listDisplays(details: true)) {
    if (!d.active || d.gdi.isEmpty || !seen.add(d.gdi)) continue;
    final cur = d.mode;
    if (cur == null) continue;
    var best = 0;
    for (final m in d.modes) {
      final same =
          (m.width == cur.width && m.height == cur.height) ||
          (m.width == cur.height && m.height == cur.width); // portrait
      // Plafond 144 Hz : au-delà, ce sont souvent des modes « overclock »
      // annoncés par l'écran mais instables (scintillement).
      // Plafond par écran demandé par l'app (24" à 120 Hz : il scintille
      // à 144).
      final cap = caps[d.id] ?? 144;
      if (same && m.hz > best && m.hz <= cap) best = m.hz;
    }
    if (best == 0 || best == cur.hz) continue;
    using((arena) {
      final name = d.gdi.toNativeUtf16(allocator: arena);
      final b = arena<Uint8>(_devModeSize);
      final bd = ByteData.sublistView(b.asTypedList(_devModeSize));
      bd.setUint16(68, _devModeSize, Endian.little);
      if (_u.enumSettings(name, 0xffffffff, b) == 0) return;
      bd.setUint32(184, best, Endian.little);
      bd.setUint32(72, 0x400000, Endian.little); // DM_DISPLAYFREQUENCY
      // CDS_UPDATEREGISTRY | CDS_NORESET : appliqué en une fois plus bas.
      if (_u.change(name, b, nullptr, 0x1 | 0x10000000, nullptr) == 0) {
        done.add('${d.name} ${cur.hz}→$best Hz');
      }
    });
  }
  if (done.isNotEmpty) _u.change(nullptr, nullptr, nullptr, 0, nullptr);
  return done;
}
