import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/android_tv.dart';
import '../store.dart';
import 'common.dart';
import 'profile_page.dart';
import 'theme.dart';
import 'device_edit_page.dart';
import 'device_screens.dart';

const _key = Color(0x1FFFFFFF);
const _keyHi = Color(0x33FFFFFF);

class _App {
  final String name, link, logo;
  const _App(this.name, this.link, this.logo);
}

const _apps = [
  _App('Prime Video', 'https://app.primevideo.com', 'assets/apps/prime.png'),
  _App('YouTube', 'https://www.youtube.com', 'assets/apps/youtube.png'),
  _App('Netflix', 'https://www.netflix.com/title', 'assets/apps/netflix.png'),
  _App('Disney+', 'https://www.disneyplus.com', 'assets/apps/disney.png'),
];

enum _Phase { idle, connecting, connected, needsPairing, offline, noIp }

class TvRemotePage extends StatefulWidget {
  final String deviceId;
  const TvRemotePage({super.key, required this.deviceId});

  @override
  State<TvRemotePage> createState() => _TvRemotePageState();
}

class _TvRemotePageState extends State<TvRemotePage> {
  _Phase phase = _Phase.idle;
  String? error;
  bool busy = false;

  HomeStore get store => context.read<HomeStore>();
  Device? get device => store.device(widget.deviceId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _connect();
      final d = device;
      final pc = d == null ? null : store.device(d.pcId);
      if (pc != null && store.hasAgent(pc)) store.loadDisplays(pc);
    });
  }

  Future<void> _connect() async {
    final d = device;
    if (d == null) return;
    if (d.ip.isEmpty) return setState(() => phase = _Phase.noIp);
    setState(() {
      phase = _Phase.connecting;
      error = null;
    });
    try {
      bool ok;
      // TV qui démarre : on réessaie tout seul au lieu de redemander le code.
      for (var i = 0; ; i++) {
        try {
          ok = await store.connectTv(d);
          break;
        } on TvException catch (_) {
          if (!d.paired || i >= 8 || !mounted) rethrow;
          await Future.delayed(const Duration(seconds: 3));
        }
      }
      if (!mounted) return;
      setState(() => phase = ok ? _Phase.connected : _Phase.needsPairing);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        phase = d.paired ? _Phase.offline : _Phase.needsPairing;
        error = '$e';
      });
    }
  }

  Future<void> _powerOn() async {
    final d = device;
    if (d == null || busy) return;
    setState(() => busy = true);
    try {
      final ok = await store.powerOnTv(d);
      if (!mounted) return;
      setState(() => phase = ok ? _Phase.connected : _Phase.needsPairing);
    } catch (e) {
      if (mounted) {
        final msg = e is TvException ? e.message : '$e';
        setState(() => error = msg);
        showMessage(context, 'Allumage impossible', msg);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pair() async {
    final d = device!;
    setState(() => busy = true);
    try {
      final pairing = await store.startPairing(d);
      if (!mounted) return;
      setState(() => busy = false);
      final ok = await showCupertinoDialog<bool>(
        context: context,
        builder: (_) => _CodeDialog(pairing: pairing),
      );
      if (ok == true) {
        await store.markPaired(d);
        await _connect();
      } else {
        await pairing.cancel();
      }
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        await showMessage(
          context,
          'Appairage impossible',
          'La TV n\'a pas répondu. Vérifie qu\'elle est allumée et sur le même Wi-Fi.\n\n$e',
        );
      }
    }
  }

  /// Vrai si la télécommande peut envoyer ; sinon guide vers l'étape manquante.
  bool _canSend() {
    switch (phase) {
      case _Phase.connected:
        return true;
      case _Phase.needsPairing:
        if (!busy) _pair();
      case _Phase.offline:
        _powerOn();
      case _Phase.noIp:
        openEditor(context, device!);
      case _Phase.idle || _Phase.connecting:
        break;
    }
    return false;
  }

  void _press(int key) {
    HapticFeedback.lightImpact();
    if (!_canSend()) return;
    guard(context, () => store.tvKey(device!, key));
  }

  void _hdmi(int n) {
    HapticFeedback.lightImpact();
    if (!_canSend()) return;
    guard(context, () => store.tvHdmi(device!, n));
  }

  void _app(String link) {
    HapticFeedback.lightImpact();
    if (!_canSend()) return;
    guard(context, () => store.tvApp(device!, link));
  }

  Widget? _banner(Device d) {
    final (
      String title,
      String text,
      String? action,
      VoidCallback? onTap,
    ) = switch (phase) {
      _Phase.connected => ('', '', null, null),
      _Phase.idle || _Phase.connecting => (
        'Connexion…',
        'Recherche de la TV sur le réseau',
        null,
        null,
      ),
      _Phase.needsPairing => (
        'Associer cette TV',
        'Une seule fois : un code va s\'afficher sur la TV allumée.',
        busy ? 'Préparation…' : 'Associer',
        busy ? null : _pair,
      ),
      _Phase.offline => (
        'TV en veille',
        busy ? 'Allumage en cours…' : 'Ou sur un autre réseau.',
        busy ? null : 'Allumer',
        busy ? null : _powerOn,
      ),
      _Phase.noIp => (
        'Adresse IP manquante',
        'Renseigne l\'adresse IP de la TV.',
        'Modifier',
        () => openEditor(context, d),
      ),
    };
    if (phase == _Phase.connected) return null;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      decoration: BoxDecoration(
        color: _key,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          if (phase == _Phase.idle || phase == _Phase.connecting) ...[
            const CupertinoActivityIndicator(),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: CupertinoColors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (action != null)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
              color: CupertinoColors.white,
              borderRadius: BorderRadius.circular(12),
              onPressed: onTap,
              child: Text(
                action,
                style: const TextStyle(
                  color: CupertinoColors.black,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final d = s.device(widget.deviceId);
    if (d == null) return const CupertinoPageScaffold(child: SizedBox());
    final tv = s.tvState(d);

    return CupertinoTheme(
      data: const CupertinoThemeData(brightness: Brightness.dark),
      child: AppScaffold(
        navigationBar: CupertinoNavigationBar(
          backgroundColor: kBar,
          border: null,
          leading: ModalRoute.of(context)?.canPop == true
              ? null
              : const ProfileButton(),
          middle: Text(
            d.name,
            style: const TextStyle(color: CupertinoColors.white),
          ),
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => openEditor(context, d),
            child: const Icon(
              CupertinoIcons.ellipsis_circle,
              color: Color(0xFF8E8E93),
            ),
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: _remote(d, tv),
            ),
          ),
        ),
      ),
    );
  }

  Widget _remote(Device d, TvState tv) {
    final status = phase != _Phase.connected
        ? ''
        : tv.isOn == false
        ? 'En veille'
        : tv.volume != null
        ? 'Volume ${tv.volume}${tv.muted == true ? ' · muet' : ''}'
        : 'Connectée';
    final banner = _banner(d);
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
      children: [
        TvScreen(tv: d, on: phase == _Phase.connected && tv.isOn != false),
        const SizedBox(height: 18),
        ?banner,
        Row(
          children: [
            Expanded(
              child: Text(
                status,
                style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 14),
              ),
            ),
            // AirPods : Google TV réserve la connexion Bluetooth à ses
            // réglages, on les ouvre directement (Télécommandes et accessoires).
            _RoundKey(
              size: 46,
              onTap: () => _app('market://launch?id=com.android.tv.settings'),
              child: const Icon(
                CupertinoIcons.headphones,
                color: CupertinoColors.white,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            _RoundKey(
              size: 46,
              color: tv.isOn == false || phase != _Phase.connected
                  ? _key
                  : CupertinoColors.systemRed,
              onTap: () => _press(TvKey.power),
              child: const Icon(
                CupertinoIcons.power,
                color: CupertinoColors.white,
                size: 21,
              ),
            ),
          ],
        ),
        _PcSwitch(tv: d),
        _TvOnlySwitch(tv: d),
        const SizedBox(height: 16),
        Center(child: _DPad(onKey: _press)),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _RoundKey(
              onTap: () => _press(TvKey.back),
              child: const Icon(
                CupertinoIcons.chevron_left,
                color: CupertinoColors.white,
              ),
            ),
            _RoundKey(
              onTap: () => _press(TvKey.home),
              child: const Icon(
                CupertinoIcons.house_fill,
                color: CupertinoColors.white,
              ),
            ),
            _RoundKey(
              onTap: () => _press(TvKey.playPause),
              child: const Icon(
                CupertinoIcons.playpause_fill,
                color: CupertinoColors.white,
              ),
            ),
            _RoundKey(
              onTap: () => _press(TvKey.mute),
              child: Icon(
                tv.muted == true
                    ? CupertinoIcons.speaker_slash_fill
                    : CupertinoIcons.speaker_fill,
                color: CupertinoColors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _Rocker(
                label: 'Volume',
                up: () => _press(TvKey.volumeUp),
                down: () => _press(TvKey.volumeDown),
                upIcon: CupertinoIcons.plus,
                downIcon: CupertinoIcons.minus,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _Rocker(
                label: 'Chaîne',
                up: () => _press(TvKey.channelUp),
                down: () => _press(TvKey.channelDown),
                upIcon: CupertinoIcons.chevron_up,
                downIcon: CupertinoIcons.chevron_down,
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        const _Label('Source'),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final i in [1, 2, 3, 4])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _Pill(label: 'HDMI $i', onTap: () => _hdmi(i)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _Pill(label: 'Choisir sur la TV', onTap: () => _press(TvKey.tvInput)),
        const SizedBox(height: 26),
        const _Label('Applications'),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final a in _apps) _AppIcon(app: a, onTap: () => _app(a.link)),
          ],
        ),
      ],
    );
  }
}

class _RoundKey extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final double size;
  final Color color;
  const _RoundKey({
    required this.child,
    required this.onTap,
    this.size = 64,
    this.color = _key,
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size(size, size),
      onPressed: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

class _Rocker extends StatelessWidget {
  final String label;
  final VoidCallback up, down;
  final IconData upIcon, downIcon;
  const _Rocker({
    required this.label,
    required this.up,
    required this.down,
    required this.upIcon,
    required this.downIcon,
  });

  @override
  Widget build(BuildContext context) {
    Widget half(IconData i, VoidCallback f) => CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(52, 52),
      onPressed: f,
      child: SizedBox(
        width: 52,
        height: 52,
        child: Icon(i, color: CupertinoColors.white, size: 22),
      ),
    );
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: _key,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          half(downIcon, down),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          half(upIcon, up),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    // Même style que les titres de section des autres pages.
    style: const TextStyle(
      color: CupertinoColors.white,
      fontSize: 20,
      fontWeight: FontWeight.w700,
    ),
  );
}

class _Pill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _Pill({required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.symmetric(vertical: 12),
    minimumSize: Size.zero,
    color: _key,
    borderRadius: BorderRadius.circular(14),
    onPressed: onTap,
    child: Text(
      label,
      style: const TextStyle(
        color: CupertinoColors.white,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// Icônes d'applications dessinées (pas d'image externe).
class _AppIcon extends StatelessWidget {
  final _App app;
  final VoidCallback onTap;
  const _AppIcon({required this.app, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const size = 64.0;
    // Logos officiels des applications (assets/apps).
    final Widget face = Image.asset(
      app.logo,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
    );
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(width: size, height: size, child: face),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: size + 12,
            child: Text(
              app.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFAEAEB2), fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pavé directionnel rond, façon télécommande Apple TV.
class _DPad extends StatelessWidget {
  final void Function(int) onKey;
  const _DPad({required this.onKey});

  @override
  Widget build(BuildContext context) {
    const size = 250.0;
    Widget arrow(Alignment a, IconData i, int key) => Align(
      alignment: a,
      child: CupertinoButton(
        padding: const EdgeInsets.all(18),
        onPressed: () => onKey(key),
        child: Icon(i, color: CupertinoColors.systemGrey, size: 26),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(color: _key, shape: BoxShape.circle),
      child: Stack(
        children: [
          arrow(Alignment.topCenter, CupertinoIcons.chevron_up, TvKey.dpadUp),
          arrow(
            Alignment.bottomCenter,
            CupertinoIcons.chevron_down,
            TvKey.dpadDown,
          ),
          arrow(
            Alignment.centerLeft,
            CupertinoIcons.chevron_left,
            TvKey.dpadLeft,
          ),
          arrow(
            Alignment.centerRight,
            CupertinoIcons.chevron_right,
            TvKey.dpadRight,
          ),
          Center(
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => onKey(TvKey.dpadCenter),
              child: Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(
                  color: _keyHi,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Text(
                  'OK',
                  style: TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeDialog extends StatefulWidget {
  final AndroidTvPairing pairing;
  const _CodeDialog({required this.pairing});
  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final ctrl = TextEditingController();
  String? error;
  bool busy = false;

  Future<void> _submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.pairing.finish(ctrl.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: const Text('Code affiché sur la TV'),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          children: [
            CupertinoTextField(
              controller: ctrl,
              autofocus: true,
              textAlign: TextAlign.center,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(
                fontSize: 22,
                letterSpacing: 6,
                fontWeight: FontWeight.w600,
              ),
              placeholder: 'A1B2C3',
              onSubmitted: (_) => _submit(),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error!,
                  style: const TextStyle(
                    color: CupertinoColors.systemRed,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: busy ? null : () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: busy ? null : _submit,
          child: const Text('Valider'),
        ),
      ],
    );
  }
}

/// « PC fixe sur la TV » : active ou coupe la sortie du PC vers cette TV.
class _PcSwitch extends StatelessWidget {
  final Device tv;
  const _PcSwitch({required this.tv});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final pc = s.device(tv.pcId);
    if (pc == null || tv.pcDisplayId.isEmpty || !s.hasAgent(pc)) {
      return const SizedBox.shrink();
    }
    final on = s.tvShowsPc(tv);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        decoration: BoxDecoration(
          color: _key,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(
              CupertinoIcons.desktopcomputer,
              color: CupertinoColors.white,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${pc.name} sur la TV',
                style: const TextStyle(
                  color: CupertinoColors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (on == null)
              const CupertinoActivityIndicator()
            else
              CupertinoSwitch(
                value: on,
                activeTrackColor: CupertinoColors.activeGreen,
                onChanged: (v) {
                  HapticFeedback.lightImpact();
                  guard(context, () => s.setTvShowsPc(tv, v));
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// « TV seule » : le PC n'affiche plus que sur la TV (câble HDMI), le 27" et
/// le 24" s'éteignent. Coupé, le PC repasse en mode bureau.
class _TvOnlySwitch extends StatefulWidget {
  final Device tv;
  const _TvOnlySwitch({required this.tv});

  @override
  State<_TvOnlySwitch> createState() => _TvOnlySwitchState();
}

class _TvOnlySwitchState extends State<_TvOnlySwitch> {
  bool busy = false;
  bool? wanted;

  Future<void> _set(bool on) async {
    final s = context.read<HomeStore>();
    final pc = s.device(widget.tv.pcId);
    if (pc == null || busy) return;
    HapticFeedback.lightImpact();
    setState(() {
      busy = true;
      wanted = on;
    });
    await guard(context, () => s.applyPcMode(pc, on ? 'tv' : 'desk'));
    if (mounted) {
      setState(() {
        busy = false;
        wanted = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final pc = s.device(widget.tv.pcId);
    if (pc == null || !s.hasAgent(pc)) return const SizedBox.shrink();
    final on = wanted ?? s.currentPcMode(pc) == 'tv';
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
        onTap: () => _set(!on),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          decoration: BoxDecoration(
            color: _key,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(
                CupertinoIcons.tv,
                color: CupertinoColors.white,
                size: 22,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'TV seule',
                  style: TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (busy)
                const CupertinoActivityIndicator()
              else
                CupertinoSwitch(
                  value: on,
                  activeTrackColor: CupertinoColors.activeGreen,
                  onChanged: _set,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
