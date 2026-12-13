import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding, AppLifecycleState;
import 'package:shared_preferences/shared_preferences.dart';

import 'local_agent.dart';
import 'models.dart';
import 'net/adb.dart';
import 'net/agent_client.dart';
import 'net/android_tv.dart';
import 'net/certificate.dart';
import 'net/govee.dart';
import 'net/reachability.dart';
import 'net/wol.dart';
import 'system_keys.dart';

/// État central de l'application : pièces, appareils et leur état en direct.
class HomeStore extends ChangeNotifier {
  List<Room> rooms = [];
  List<Device> devices = [];
  List<Profile> profiles = [];
  String? currentProfileId;
  final Map<String, List<PcDisplay>> displays = {};
  final Map<String, AudioState> audio = {};
  final Map<String, String> agentErrors = {};
  final Map<String, OnlineStatus> status = {};
  final Map<String, GoveeState> lights = {};
  final Map<String, TvState> tvs = {};
  final Map<String, AndroidTvRemote> _remotes = {};
  ClientIdentity? _identity;
  Timer? _timer;
  bool loaded = false;

  static const _kHome = 'home.v2';
  static const _kProfile = 'profile.current';
  static const _kIdentity = 'atv.identity.v1';
  static const _kWakeRelay = 'wake.relay';

  /// Adresse du relais de réveil (décodeur Bbox avec Termux), vide si aucun.
  String wakeRelay = '';

  Future<void> setWakeRelay(String ip) async {
    wakeRelay = ip.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kWakeRelay, wakeRelay);
    notifyListeners();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kHome);
    if (raw != null) {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      rooms = (j['rooms'] as List).map((e) => Room.fromJson(e)).toList();
      devices = (j['devices'] as List).map((e) => Device.fromJson(e)).toList();
      profiles = (j['profiles'] as List? ?? [])
          .map((e) => Profile.fromJson(e))
          .toList();
    } else {
      final d = defaultHome();
      rooms = d.$1;
      devices = d.$2;
    }
    if (profiles.isEmpty) profiles = defaultProfiles();
    currentProfileId = prefs.getString(_kProfile);
    wakeRelay = prefs.getString(_kWakeRelay) ?? '';
    if (profile == null) currentProfileId = null;
    final id = prefs.getString(_kIdentity);
    if (id != null) {
      try {
        _identity = ClientIdentity.fromJson(jsonDecode(id));
      } catch (_) {}
    }
    loaded = true;
    notifyListeners();
    _linkLocalAgent();
    // Ctrl+Alt+J / B / T sur le PC : mode jeu, bureau, TV seule.
    SystemKeys.listenHotkeys((mode) {
      final pc = hostDevice(devices);
      if (pc != null && hasAgent(pc)) {
        unawaited(applyPcMode(pc, mode).catchError((_) {}));
      }
    });
    refreshAll();
    // App en arrière-plan (jeu au premier plan) : actualisation espacée.
    var ticks = 0;
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      ticks++;
      final fg =
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (fg || ticks % 6 == 0) refreshAll();
    });
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kHome,
      jsonEncode({
        'rooms': rooms.map((r) => r.toJson()).toList(),
        'devices': devices.map((d) => d.toJson()).toList(),
      }),
    );
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    for (final r in _remotes.values) {
      r.disconnect();
    }
    super.dispose();
  }

  // ---------- Comptes ----------

  Profile? get profile =>
      profiles.where((p) => p.id == currentProfileId).firstOrNull;

  /// Appareils affichés dans la barre du bas du compte actuel.
  List<Device> get tabDevices => [
    for (final id in profile?.tabs ?? const <String>[]) ?device(id),
  ];

  Future<void> selectProfile(String? id) async {
    currentProfileId = id;
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_kProfile);
    } else {
      await prefs.setString(_kProfile, id);
    }
    notifyListeners();
  }

  Future<void> toggleTab(Device d) async {
    final p = profile;
    if (p == null) return;
    if (p.tabs.contains(d.id)) {
      p.tabs.remove(d.id);
    } else if (p.tabs.length < 4) {
      p.tabs.add(d.id);
    }
    await save();
  }

  // ---------- Pièces et appareils ----------

  Room? room(String id) => rooms.where((r) => r.id == id).firstOrNull;
  Device? device(String id) => devices.where((d) => d.id == id).firstOrNull;
  List<Device> inRoom(String roomId) =>
      devices.where((d) => d.roomId == roomId).toList();
  List<Device> ofKind(DeviceKind k) =>
      devices.where((d) => d.kind == k).toList();
  int get onlineCount =>
      devices.where((d) => status[d.id] == OnlineStatus.online).length;

  String _newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}';

  Future<Device> addDevice(
    DeviceKind kind, {
    String name = '',
    String ip = '',
    String? roomId,
    String model = '',
  }) async {
    final d = Device(
      id: _newId(kind.name),
      name: name.isEmpty ? kind.label : name,
      kind: kind,
      roomId: roomId ?? rooms.first.id,
      ip: ip,
      model: model,
    );
    devices.add(d);
    await save();
    refresh(d);
    return d;
  }

  Future<void> removeDevice(Device d) async {
    devices.remove(d);
    for (final p in profiles) {
      p.tabs.remove(d.id);
    }
    await _remotes.remove(d.id)?.disconnect();
    await save();
  }

  Future<Room> addRoom(String name, String icon) async {
    final r = Room(id: _newId('piece'), name: name, icon: icon);
    rooms.add(r);
    await save();
    return r;
  }

  Future<void> removeRoom(Room r) async {
    if (rooms.length <= 1) return;
    rooms.remove(r);
    for (final d in devices.where((d) => d.roomId == r.id)) {
      d.roomId = rooms.first.id;
    }
    await save();
  }

  // ---------- État en direct ----------

  Future<void> refreshAll() => Future.wait(devices.map(refresh));

  Future<void> refresh(Device d) async {
    if (d.ip.isEmpty) {
      status[d.id] = OnlineStatus.unknown;
      notifyListeners();
      return;
    }
    switch (d.kind) {
      case DeviceKind.light:
        final s = await GoveeLan.instance.status(d.ip).catchError((_) => null);
        if (s != null) lights[d.id] = s;
        status[d.id] = s != null ? OnlineStatus.online : OnlineStatus.offline;
      case DeviceKind.tv:
        final ok = await isReachable(d.ip, [kRemotePort]);
        status[d.id] = ok ? OnlineStatus.online : OnlineStatus.offline;
        // Même état sur tous les appareils : on demande à la TV elle-même
        // (une vieille connexion pouvait garder « en veille »).
        final r = _remotes[d.id];
        if (!ok && r != null && !r.isConnected) tvs.remove(d.id);
        if (ok && d.paired && (r == null || !r.isConnected)) {
          unawaited(connectTv(d).then((_) {}, onError: (_) {}));
        } else if (ok && d.paired && tvs[d.id]?.isOn == false) {
          // « En veille » alors que la TV répond : elle n'envoie pas toujours
          // son rallumage à toutes les connexions ouvertes (le Mac restait
          // bloqué sur « En veille »). Une connexion neuve redonne l'état réel.
          unawaited(
            r!
                .disconnect()
                .then((_) => connectTv(d))
                .then((_) {}, onError: (_) {}),
          );
        }
      case DeviceKind.computer:
        // Ports courants Windows (SMB, RPC, RDP) et Mac (SSH, partage d'écran).
        final ok = await isReachable(d.ip, [
          kAgentPort,
          445,
          135,
          3389,
          22,
          5900,
          548,
        ]);
        status[d.id] = ok ? OnlineStatus.online : OnlineStatus.offline;
        if (ok) pcSleeping.remove(d.id);
        if (ok && hasAgent(d)) {
          await loadDisplays(d);
          try {
            final st = await agent(d).status();
            pcLocked[d.id] = st['locked'] == true || st['screenOff'] == true;
          } catch (_) {}
        }
    }
    notifyListeners();
  }

  // ---------- Lumières ----------

  GoveeState lightState(Device d) =>
      lights[d.id] ?? const GoveeState(on: false, brightness: 100);

  Future<void> setLight(
    Device d, {
    bool? on,
    int? brightness,
    (int, int, int)? rgb,
    int? kelvin,
  }) async {
    final cur = lightState(d);
    final g = GoveeLan.instance;
    if (on != null) await g.power(d.ip, on);
    if (brightness != null) await g.brightness(d.ip, brightness);
    if (rgb != null) await g.color(d.ip, rgb.$1, rgb.$2, rgb.$3);
    if (kelvin != null) await g.whiteTemperature(d.ip, kelvin);
    lights[d.id] = GoveeState(
      on:
          on ??
          (brightness != null || rgb != null || kelvin != null ? true : cur.on),
      brightness: brightness ?? cur.brightness,
      r: rgb?.$1 ?? cur.r,
      g: rgb?.$2 ?? cur.g,
      b: rgb?.$3 ?? cur.b,
      kelvin: kelvin ?? (rgb != null ? 0 : cur.kelvin),
    );
    notifyListeners();
  }

  // ---------- Ordinateurs ----------

  /// Cet ordinateur se pilote tout seul : son agent est relié sans code.
  Future<void> _linkLocalAgent() async {
    try {
      if (await linkLocalAgent(devices)) {
        await save();
        notifyListeners();
      }
    } catch (_) {}
    // Les autres ordinateurs : retrouve leur adresse si elle manque.
    final host = hostDevice(devices);
    for (final pc in devices.where(
      (d) =>
          d.kind == DeviceKind.computer && d != host && d.agentToken.isNotEmpty,
    )) {
      unawaited(locateAgent(pc));
    }
  }

  /// Vérifie que l'agent de [pc] répond ; sinon le cherche sur le réseau.
  Future<bool> locateAgent(Device pc) async {
    if (pc.agentToken.isEmpty) return false;
    if (pc.ip.isNotEmpty) {
      try {
        await AgentClient(pc.ip, pc.agentToken).displays();
        return true;
      } catch (_) {}
    }
    final ip = await findAgent(pc.agentToken);
    if (ip == null) return false;
    pc.ip = ip;
    await save();
    notifyListeners();
    return true;
  }

  Future<void> wake(Device d) async {
    // Les ordinateurs allumés relaient aussi le réveil (le PC filaire
    // réveille la TV là où le Wi-Fi du Mac n'y arrive pas).
    if (d.kind == DeviceKind.tv) {
      for (final pc in devices.where(
        (c) => hasAgent(c) && status[c.id] == OnlineStatus.online,
      )) {
        unawaited(agent(pc).wol(d.mac, d.ip).catchError((_) {}));
      }
    }
    if (wakeRelay.isNotEmpty) {
      unawaited(wakeViaRelay(d.mac, wakeRelay).catchError((_) {}));
    }
    await wakeOnLan(d.mac, ip: d.ip.isEmpty ? null : d.ip);
  }

  bool hasAgent(Device d) =>
      d.kind == DeviceKind.computer &&
      d.ip.isNotEmpty &&
      d.agentToken.isNotEmpty;

  /// Code saisi mais adresse encore inconnue (recherche en cours).
  bool agentPending(Device d) =>
      d.kind == DeviceKind.computer && d.ip.isEmpty && d.agentToken.isNotEmpty;

  AgentClient agent(Device d) {
    if (!hasAgent(d)) throw AgentException('Agent non configuré sur ${d.name}');
    return AgentClient(d.ip, d.agentToken);
  }

  Future<void> loadDisplays(Device pc) async {
    try {
      displays[pc.id] = await agent(pc).displays();
      agentErrors.remove(pc.id);
      _linkTvDisplay(pc);
    } catch (e) {
      agentErrors[pc.id] = '$e';
    }
    notifyListeners();
  }

  Future<void> setDisplay(Device pc, String displayId, bool on) async {
    await agent(pc).setDisplay(displayId, on);
    await Future.delayed(const Duration(milliseconds: 800));
    await _maxRefresh(pc);
    await loadDisplays(pc);
  }

  /// Sortie son avant le passage sur la TV, pour la remettre en mode bureau.
  final _audioBeforeTv = <String, String>{};

  bool _tvLikeAudio(String name, Device? tv) {
    final n = name.toLowerCase();
    final brand = (tv?.model ?? '').split(' ').first.toLowerCase();
    return RegExp(r'(^|\W)tv(\W|$)').hasMatch(n) ||
        ['tcl', 'hisense', 'bravia', 'philips'].any(n.contains) ||
        (brand.length > 2 && n.contains(brand));
  }

  /// Mode jeu et TV seule : le son du PC part sur la TV (HDMI). Mode bureau :
  /// il revient sur la sortie d'avant.
  Future<void> _audioToTv(Device pc, bool toTv) async {
    final tv = linkedTv(pc);
    try {
      // La sortie HDMI de la TV apparaît quelques secondes après l'écran.
      for (var i = 0; i < (toTv ? 4 : 1); i++) {
        final a = await agent(pc).audio();
        audio[pc.id] = a;
        final cur = a.current;
        if (toTv) {
          final out = a.outputs
              .where((o) => _tvLikeAudio(o.name, tv))
              .firstOrNull;
          if (out == null) {
            await Future.delayed(const Duration(seconds: 2));
            continue;
          }
          if (out.isDefault) return;
          if (cur != null && !_tvLikeAudio(cur.name, tv)) {
            _audioBeforeTv[pc.id] = cur.id;
          }
          await agent(pc).setOutput(out.id);
          return;
        }
        if (cur == null || !_tvLikeAudio(cur.name, tv)) return;
        final back =
            _audioBeforeTv[pc.id] ??
            a.outputs.where((o) => !_tvLikeAudio(o.name, tv)).firstOrNull?.id;
        if (back != null) await agent(pc).setOutput(back);
      }
    } catch (_) {
      // Son inchangé : les écrans, eux, ont bien changé.
    }
  }

  /// Après chaque changement d'écrans : fréquence max partout (Windows
  /// repasse souvent à 60 Hz quand un écran se rallume ou se duplique).
  Future<void> _maxRefresh(Device pc) async {
    try {
      await Future.delayed(const Duration(milliseconds: 600));
      // Le 24" (second écran) scintille à 144 Hz : 120 Hz pour lui.
      final mons = pcMonitors(pc);
      await agent(pc).maxRefresh({if (mons.length >= 2) mons[1].id: 120});
    } catch (_) {
      // Ancien agent ou Mac : sans effet.
    }
  }

  Future<void> setDisplayMode(
    Device pc,
    String displayId,
    (int, int, int) mode,
  ) async {
    await agent(pc).setMode(displayId, mode.$1, mode.$2, mode.$3);
    await loadDisplays(pc);
  }

  /// Session verrouillée ou écran éteint (affiché sous l'ordinateur).
  final pcLocked = <String, bool>{};

  /// Mis en veille depuis l'app : « En veille » jusqu'à son retour.
  final pcSleeping = <String>{};

  Future<void> pcPower(Device pc, String action) async {
    await agent(pc).power(action);
    switch (action) {
      case 'lock':
        pcLocked[pc.id] = true;
      case 'sleep' || 'shutdown':
        if (action == 'sleep') pcSleeping.add(pc.id);
        status[pc.id] = OnlineStatus.offline;
    }
    notifyListeners();
    // Vérifie l'état réel quelques secondes plus tard.
    unawaited(
      Future.delayed(
        Duration(seconds: action == 'lock' ? 4 : 30),
        () => refresh(pc),
      ),
    );
  }

  /// Affiche (ou retire) le PC sur une TV branchée en HDMI, sans toucher au câble :
  /// l'écran TV est activé/désactivé côté Windows et la TV bascule d'entrée.
  Future<void> setTvShowsPc(Device tv, bool on) async {
    final pc = device(tv.pcId);
    if (pc == null || tv.pcDisplayId.isEmpty) {
      throw AgentException('Choisis d\'abord quel écran du PC est cette TV');
    }
    await setDisplay(pc, tv.pcDisplayId, on);
    if (tv.ip.isEmpty) return;
    try {
      if (on && tv.pcHdmiInput > 0) {
        await tvKey(
          tv,
          [TvKey.hdmi1, TvKey.hdmi2, TvKey.hdmi3, TvKey.hdmi4][tv.pcHdmiInput -
              1],
        );
      } else if (!on) {
        await tvKey(tv, TvKey.home);
      }
    } catch (_) {
      // TV non associée : l'écran du PC a quand même changé
    }
  }

  // ---------- Son ----------

  Future<void> loadAudio(Device pc) async {
    audio[pc.id] = await agent(pc).audio();
    notifyListeners();
  }

  Future<void> setAudioOutput(Device pc, String id) async {
    await agent(pc).setOutput(id);
    await loadAudio(pc);
  }

  Future<void> setBluetooth(Device pc, String address, bool connect) async {
    await agent(pc).bluetooth(address, connect);
    await Future.delayed(const Duration(seconds: 3));
    await loadAudio(pc);
  }

  // ---------- Modes du PC ----------

  Device? linkedTv(Device pc) => devices
      .where((t) => t.kind == DeviceKind.tv && t.pcId == pc.id)
      .firstOrNull;

  /// Écrans du PC sans la TV, du plus grand au plus petit (diagonale,
  /// stable même quand un écran est éteint).
  List<PcDisplay> pcMonitors(Device pc) {
    final tvIds = devices
        .where((t) => t.kind == DeviceKind.tv && t.pcId == pc.id)
        .map((t) => t.pcDisplayId)
        .toSet();
    final list = (displays[pc.id] ?? const <PcDisplay>[])
        .where((d) => !tvIds.contains(d.id) && !d.looksLikeTv)
        .toList();
    int score(PcDisplay d) {
      if (d.inches != null) return d.inches! * 100000000;
      final best = d.modes.isEmpty ? null : d.modes.first;
      final w = d.width ?? best?.$1 ?? 0, h = d.height ?? best?.$2 ?? 0;
      return w * h;
    }

    list.sort((a, b) {
      final c = score(b).compareTo(score(a));
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return list;
  }

  /// La TV reliée au PC retrouve toute seule son écran côté PC.
  void _linkTvDisplay(Device pc) {
    final tv = linkedTv(pc);
    final list = displays[pc.id];
    if (tv == null || list == null) return;
    if (list.any((d) => d.id == tv.pcDisplayId)) return;
    final match = list.where((d) => d.looksLikeTv).firstOrNull;
    if (match == null) return;
    tv.pcDisplayId = match.id;
    unawaited(save());
  }

  /// « desk » : tous les écrans du PC allumés, PC retiré de la TV.
  /// « gaming » : seul le grand écran reste allumé, la TV s'allume sur la console.
  /// Mode bureau : 24" en portrait à gauche, 27" au milieu, TV débranchée.
  /// Mode jeu : 27" seul, TV allumée sur HDMI 1 qui duplique le 27".
  Future<void> applyPcMode(Device pc, String mode) async {
    final tv = linkedTv(pc);
    final gaming = mode == 'gaming';
    final tvOnly = mode == 'tv';
    final problems = <String>[];

    // La TV d'abord en mode jeu : elle doit être allumée pour que le PC la voie.
    if (gaming || tvOnly) {
      if (tv == null || tv.ip.isEmpty) {
        problems.add('TV : aucune TV reliée à ${pc.name}.');
      } else {
        try {
          if (!await powerOnTv(tv)) throw TvException('associe d\'abord la TV');
          await Future.delayed(const Duration(seconds: 2));
          await tvHdmi(
            tv,
            tvOnly && tv.pcHdmiInput > 0
                ? tv.pcHdmiInput
                : tv.consoleHdmiInput > 0
                ? tv.consoleHdmiInput
                : 1,
          );
        } catch (e) {
          problems.add('TV : ${e is TvException ? e.message : e}');
        }
      }
    }

    if (!hasAgent(pc)) {
      problems.add('Écrans : installe L House sur ${pc.name}.');
      throw ModeException(problems.join('\n'));
    }
    try {
      await loadDisplays(pc);
      final mons = pcMonitors(pc);
      if (mons.isEmpty) {
        throw AgentException(agentErrors[pc.id] ?? 'Le PC ne répond pas.');
      }
      final main = mons.first;
      final keep = gaming ? {main.id} : mons.map((d) => d.id).toSet();
      final a = agent(pc);
      String? tvDisplay() {
        final list = displays[pc.id] ?? const <PcDisplay>[];
        return list.where((d) => d.id == tv?.pcDisplayId).firstOrNull?.id ??
            list.where((d) => d.looksLikeTv).firstOrNull?.id;
      }

      // TV seule : la TV en écran unique, le 27" et le 24" éteints.
      if (tvOnly) {
        String? id;
        for (var i = 0; i < 8 && id == null; i++) {
          await loadDisplays(pc);
          id = tvDisplay();
          if (id == null) await Future.delayed(const Duration(seconds: 2));
        }
        if (id == null) throw AgentException('TV non détectée par le PC');
        final cur = (displays[pc.id] ?? const <PcDisplay>[])
            .where((d) => d.id == id)
            .firstOrNull;
        // Dupliquée (mode jeu) : on la sépare d'abord du 27".
        if (cur != null && cur.active) {
          await a.setDisplay(id, false);
          await Future.delayed(const Duration(milliseconds: 900));
        }
        await a.setDisplay(id, true);
        await Future.delayed(const Duration(milliseconds: 1200));
        for (final d in mons.where((d) => d.active)) {
          await a.setDisplay(d.id, false);
          await Future.delayed(const Duration(milliseconds: 700));
        }
        // TV seule : toujours en 2K (2560×1440) à 120 Hz ; 1080p 120 Hz si
        // la TV ne propose pas le 1440p.
        try {
          await a.setMode(id, 2560, 1440, 120);
        } catch (_) {
          try {
            await a.setMode(id, 1920, 1080, 120);
          } catch (e) {
            problems.add('TV en 2K 120 Hz : $e');
          }
        }
        await _maxRefresh(pc);
        await _audioToTv(pc, true);
        await loadDisplays(pc);
        if (problems.isNotEmpty) throw ModeException(problems.join('\n'));
        return;
      }

      // Depuis « TV seule » : on rallume le 27" avant de couper la TV
      // (Windows garde toujours au moins un écran).
      if (!mons.any((d) => d.active)) {
        await a.setDisplay(main.id, true);
        await Future.delayed(const Duration(milliseconds: 900));
      }

      // Bureau : on coupe d'abord la TV (fin de la duplication), sinon
      // Windows refuse de rallumer le 24" (erreur 87).
      if (!gaming) {
        final id = tvDisplay();
        if (id != null &&
            (displays[pc.id] ?? const <PcDisplay>[]).any(
              (d) => d.id == id && d.active,
            )) {
          await a.setDisplay(id, false);
          await Future.delayed(const Duration(milliseconds: 900));
        }
      }
      // On allume d'abord, puis on éteint (Windows garde toujours un écran).
      for (final d in mons.where((d) => keep.contains(d.id) && !d.active)) {
        await a.setDisplay(d.id, true);
        await Future.delayed(const Duration(milliseconds: 700));
      }
      for (final d in mons.where((d) => !keep.contains(d.id) && d.active)) {
        await a.setDisplay(d.id, false);
        await Future.delayed(const Duration(milliseconds: 700));
      }
      if (gaming) {
        // La TV met quelques secondes à apparaître côté PC après l'allumage.
        Object? err;
        for (var i = 0; i < 6; i++) {
          await loadDisplays(pc);
          final id = tvDisplay();
          if (id != null) {
            try {
              await a.cloneDisplay(id, main.id);
              err = null;
              break;
            } catch (e) {
              err = e;
            }
          } else {
            err = 'TV non détectée par le PC';
          }
          await Future.delayed(const Duration(seconds: 2));
        }
        if (err != null) problems.add('Duplication sur la TV : $err');
      } else if (mons.length >= 2) {
        await a.arrangeDesk(main.id, mons[1].id);
      }
      await _maxRefresh(pc);
      await _audioToTv(pc, gaming);
      await loadDisplays(pc);
    } on ModeException {
      rethrow;
    } catch (e) {
      problems.add('Écrans : $e');
    }
    if (problems.isNotEmpty) throw ModeException(problems.join('\n'));
  }

  /// Mode actuel déduit de l'état des écrans (null si inconnu ou autre).
  String? currentPcMode(Device pc) {
    if (displays[pc.id] == null) return null;
    final mons = pcMonitors(pc);
    if (mons.length < 2) return null;
    final on = mons.where((d) => d.active).map((d) => d.id).toSet();
    if (on.isEmpty) return 'tv';
    if (on.length == mons.length) return 'desk';
    if (on.length == 1 && on.contains(mons.first.id)) return 'gaming';
    return null;
  }

  bool? tvShowsPc(Device tv) {
    final list = displays[tv.pcId];
    if (list == null) return null;
    return list.where((d) => d.id == tv.pcDisplayId).firstOrNull?.active;
  }

  // ---------- Télévisions ----------

  Future<ClientIdentity>? _identityFuture;

  /// Certificat de cet appareil pour la TV. Une seule génération, même si
  /// plusieurs connexions le demandent en même temps (sinon l'association
  /// était faite avec un certificat et le suivant en enregistrait un autre :
  /// la TV redemandait le code à chaque lancement).
  Future<ClientIdentity> identity() {
    if (_identity != null) return Future.value(_identity!);
    return _identityFuture ??= () async {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kIdentity);
      if (saved != null) {
        try {
          return _identity = ClientIdentity.fromJson(jsonDecode(saved));
        } catch (_) {}
      }
      final id = await compute(_generateIdentity, null);
      await prefs.setString(_kIdentity, jsonEncode(id.toJson()));
      return _identity = id;
    }();
  }

  TvState tvState(Device d) => tvs[d.id] ?? const TvState();

  // ---------- Image de la TV (ADB, mode développeur) ----------

  static const _kAdbKey = 'adb.key.v1';
  AdbKey? _adbKey;
  final _adb = <String, AdbConnection>{};

  /// 'approve' : la TV attend « Autoriser » ; 'off' : débogage réseau coupé.
  final tvImageState = <String, String>{};

  Future<AdbKey>? _adbKeyFuture;
  Future<AdbKey> _getAdbKey() => _adbKeyFuture ??= _loadAdbKey();

  Future<AdbKey> _loadAdbKey() async {
    if (_adbKey != null) return _adbKey!;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kAdbKey);
    if (raw != null) {
      try {
        return _adbKey = AdbKey.fromJson(jsonDecode(raw));
      } catch (_) {}
    }
    final k = await compute(_generateAdbKey, null);
    await prefs.setString(_kAdbKey, jsonEncode(k.toJson()));
    return _adbKey = k;
  }

  void _setImageState(Device tv, String? v) {
    if (tvImageState[tv.id] == v) return;
    v == null ? tvImageState.remove(tv.id) : tvImageState[tv.id] = v;
    notifyListeners();
  }

  /// Images de l'écran de la TV, une toutes les 2 s, tant qu'on écoute.
  Stream<Uint8List> tvFrames(Device tv) {
    var stopped = false;
    late StreamController<Uint8List> ctrl;
    Future<void> run() async {
      while (!stopped && tv.ip.isNotEmpty) {
        var conn = _adb[tv.id];
        try {
          if (conn == null || !conn.isConnected) {
            if (!await isReachable(tv.ip, [kAdbPort])) {
              _setImageState(tv, 'off');
              await Future.delayed(const Duration(seconds: 10));
              continue;
            }
            conn = _adb[tv.id] = AdbConnection(tv.ip, await _getAdbKey());
            final c = conn;
            final waiting = Timer.periodic(const Duration(seconds: 1), (_) {
              if (c.waitingApproval) _setImageState(tv, 'approve');
            });
            try {
              await c.connect();
            } finally {
              waiting.cancel();
            }
          }
          final started = DateTime.now();
          final png = await conn.screenshot();
          _setImageState(tv, null);
          if (png.length > 100 && !stopped) ctrl.add(png);
          final wait =
              1900 - DateTime.now().difference(started).inMilliseconds;
          if (wait > 0) await Future.delayed(Duration(milliseconds: wait));
        } catch (_) {
          conn?.close();
          _adb.remove(tv.id);
          await Future.delayed(const Duration(seconds: 3));
        }
      }
    }

    ctrl = StreamController<Uint8List>(
      onListen: run,
      onCancel: () => stopped = true,
    );
    return ctrl.stream;
  }

  Future<AndroidTvPairing> startPairing(Device d) async {
    final p = AndroidTvPairing(d.ip, await identity());
    await p.start();
    return p;
  }

  Future<void> markPaired(Device d) async {
    d.paired = true;
    await save();
  }

  /// Connecte la télécommande. Renvoie false si la TV demande un appairage.
  Future<bool> connectTv(Device d) async {
    var r = _remotes[d.id];
    if (r != null && r.host != d.ip) {
      await r.disconnect();
      r = null;
    }
    if (r == null) {
      r = AndroidTvRemote(d.ip, await identity());
      _remotes[d.id] = r;
      r.states.listen((s) {
        tvs[d.id] = s;
        notifyListeners();
      });
    }
    try {
      await r.connect();
      _tvRefusedSince.remove(d.id);
      return true;
    } on TvException catch (e) {
      if (e.message != 'pairing') rethrow;
      // Une TV déjà associée refuse souvent la connexion pendant qu'elle
      // démarre ou sort de veille : ce n'est pas un oubli de l'association.
      // On ne redemande le code que si elle refuse pendant plus de 2 minutes
      // d'affilée alors qu'elle est allumée.
      if (d.paired) {
        final now = DateTime.now();
        final last = _tvRefusedLast[d.id];
        // Un refus isolé d'hier ne compte pas : seule une série continue.
        if (last == null || now.difference(last).inSeconds > 30) {
          _tvRefusedSince[d.id] = now;
        }
        _tvRefusedLast[d.id] = now;
        final first = _tvRefusedSince[d.id]!;
        if (now.difference(first) < const Duration(minutes: 2)) {
          throw TvException('La TV démarre, réessaie dans quelques secondes.');
        }
      }
      _tvRefusedSince.remove(d.id);
      d.paired = false;
      await save();
      return false;
    }
  }

  /// Premier refus de connexion d'une TV associée (remis à zéro dès qu'elle
  /// accepte).
  final Map<String, DateTime> _tvRefusedSince = {};
  final Map<String, DateTime> _tvRefusedLast = {};

  AndroidTvRemote? remote(Device d) => _remotes[d.id];

  /// Allume une TV en veille : réveil réseau (Wake-on-LAN/Wi-Fi) si l'adresse
  /// MAC est connue, puis connexion et touche Marche si l'écran est éteint.
  Future<bool> powerOnTv(Device d) async {
    // Une TV éteinte coupe son Wi-Fi sans fermer la connexion : on repart
    // d'une connexion neuve au lieu d'écrire dans le vide.
    final old = _remotes[d.id];
    if (old != null && (!old.isConnected || tvState(d).isOn != true)) {
      _remotes.remove(d.id);
      try {
        await old.disconnect().timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    final deadline = DateTime.now().add(const Duration(seconds: 40));
    var tries = 0;
    while (DateTime.now().isBefore(deadline)) {
      if (d.mac.isNotEmpty && tries % 3 == 0) {
        try {
          await wake(d);
        } catch (_) {}
      }
      tries++;
      try {
        if (!await connectTv(d)) return false; // association nécessaire
        await Future.delayed(const Duration(milliseconds: 1200));
        if (tvState(d).isOn != true) _remotes[d.id]?.sendKey(TvKey.power);
        return true;
      } catch (_) {
        await Future.delayed(const Duration(seconds: 2));
      }
    }
    throw TvException(
      d.mac.isEmpty
          ? 'TV injoignable. Ajoute son adresse MAC pour l\'allumer depuis la veille.'
          : 'La TV ne répond pas. Sur la TV : Paramètres › Système › Alimentation et énergie, active la mise en marche par le réseau (Wake on LAN / Wi-Fi).',
    );
  }

  Future<void> tvKey(Device d, int key) async {
    final r = _remotes[d.id];
    // TV en veille : la touche Marche la réveille (Wake-on-LAN + réessais).
    if (key == TvKey.power &&
        (r == null || !r.isConnected || tvState(d).isOn != true)) {
      if (!await powerOnTv(d)) throw TvException('Appairage nécessaire');
      return;
    }
    if (r == null || !r.isConnected) {
      if (!await connectTv(d)) throw TvException('Appairage nécessaire');
    }
    _remotes[d.id]!.sendKey(key);
  }

  /// Passe la TV sur l'entrée HDMI [n] (1 à 4). La touche HDMI seule est
  /// ignorée par beaucoup de Google TV : sur les TCL on ouvre aussi l'entrée
  /// directement.
  Future<void> tvHdmi(Device d, int n) async {
    await tvKey(d, [TvKey.hdmi1, TvKey.hdmi2, TvKey.hdmi3, TvKey.hdmi4][n - 1]);
    if ('${d.name} ${d.model}'.toLowerCase().contains('tcl')) {
      final hw = 1413744128 + 256 * (n - 1);
      await Future.delayed(const Duration(milliseconds: 300));
      _remotes[d.id]?.launchApp(
        'content://android.media.tv/passthrough/com.tcl.tvinput%2F.passthroughinput.TvPassThroughService%2FHW$hw',
      );
    }
  }

  // ---------- Scènes ----------

  /// Soirée : lumières tamisées et chaudes, TV allumée sur [appLink] (YouTube
  /// par défaut, null = juste allumée). Renvoie ce qui n'a pas marché.
  Future<List<String>> sceneEvening(String? appLink) async {
    final problems = <String>[];
    await Future.wait([
      for (final l in ofKind(DeviceKind.light).where((l) => l.ip.isNotEmpty))
        setLight(l, on: true, brightness: 25, kelvin: 2700).catchError(
          (Object e) => problems.add('${l.name} : $e'),
        ),
      () async {
        final tv = ofKind(
          DeviceKind.tv,
        ).where((t) => t.ip.isNotEmpty).firstOrNull;
        if (tv == null) return;
        try {
          if (!await powerOnTv(tv)) throw TvException('associe d\'abord la TV');
          if (appLink != null) {
            await Future.delayed(const Duration(seconds: 2));
            await tvApp(tv, appLink);
          }
        } catch (e) {
          problems.add('TV : ${e is TvException ? e.message : e}');
        }
      }(),
    ]);
    return problems;
  }

  /// Tout éteindre : lumières et TV.
  Future<List<String>> sceneAllOff() async {
    final problems = <String>[];
    await Future.wait([
      for (final l in ofKind(DeviceKind.light).where((l) => l.ip.isNotEmpty))
        setLight(
          l,
          on: false,
        ).catchError((Object e) => problems.add('${l.name} : $e')),
      for (final tv in ofKind(DeviceKind.tv).where((t) => t.ip.isNotEmpty))
        () async {
          final r = _remotes[tv.id];
          if (r == null || !r.isConnected || tvState(tv).isOn != true) return;
          r.sendKey(TvKey.power);
        }().catchError((Object e) => problems.add('${tv.name} : $e')),
    ]);
    return problems;
  }

  Future<void> tvApp(Device d, String link) async {
    final r = _remotes[d.id];
    if (r == null || !r.isConnected) {
      if (!await connectTv(d)) throw TvException('Appairage nécessaire');
    }
    _remotes[d.id]!.launchApp(link);
  }
}

ClientIdentity _generateIdentity(Object? _) => ClientIdentity.generate();

AdbKey _generateAdbKey(Object? _) => AdbKey.generate();

class ModeException implements Exception {
  final String message;
  ModeException(this.message);
  @override
  String toString() => message;
}
