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

const _bg = kBase;
const _key = Color(0x1FFFFFFF);
const _keyHi = Color(0x33FFFFFF);

const _apps = <(String, String, Color)>[
  ('Netflix', 'https://www.netflix.com/title', Color(0xFFE50914)),
  ('YouTube', 'https://www.youtube.com', Color(0xFFFF0000)),
  ('Prime Video', 'https://app.primevideo.com', Color(0xFF00A8E1)),
  ('Disney+', 'https://www.disneyplus.com', Color(0xFF113CCF)),
  ('Spotify', 'spotify://', Color(0xFF1DB954)),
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
      final ok = await store.connectTv(d);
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

  void _press(int key) {
    HapticFeedback.lightImpact();
    guard(context, () => store.tvKey(device!, key));
  }

  void _sources() {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Source'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              _press(TvKey.tvInput);
            },
            child: const Text('Choisir sur la TV'),
          ),
          for (final (i, k) in [
            (1, TvKey.hdmi1),
            (2, TvKey.hdmi2),
            (3, TvKey.hdmi3),
            (4, TvKey.hdmi4),
          ])
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                _press(k);
              },
              child: Text('HDMI $i'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Annuler'),
        ),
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
      child: CupertinoPageScaffold(
        backgroundColor: _bg,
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
        child: Stack(
          children: [
            const Positioned.fill(child: AppBackground()),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: switch (phase) {
                    _Phase.connected => _remote(d, tv),
                    _Phase.idle || _Phase.connecting => const Center(
                      child: CupertinoActivityIndicator(radius: 14),
                    ),
                    _Phase.needsPairing => _info(
                      CupertinoIcons.link,
                      'Associer cette TV',
                      'Une seule fois : un code à 6 caractères va s\'afficher sur la TV. Elle doit être allumée.',
                      busy ? null : _pair,
                      busy ? 'Préparation…' : 'Afficher le code sur la TV',
                    ),
                    _Phase.offline => _info(
                      CupertinoIcons.wifi_slash,
                      'TV injoignable',
                      'Elle est peut-être éteinte complètement ou sur un autre réseau.${error == null ? '' : '\n\n$error'}',
                      _connect,
                      'Réessayer',
                    ),
                    _Phase.noIp => _info(
                      CupertinoIcons.number,
                      'Adresse IP à renseigner',
                      'Indique l\'adresse IP de la TV, ou utilise la recherche automatique dans Réglages.',
                      () => openEditor(context, d),
                      'Modifier',
                    ),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _info(
    IconData icon,
    String title,
    String text,
    VoidCallback? action,
    String label,
  ) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 56, color: CupertinoColors.systemGrey),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: CupertinoColors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: CupertinoColors.systemGrey),
          ),
          const SizedBox(height: 22),
          CupertinoButton(
            color: CupertinoColors.white,
            disabledColor: const Color(0x66FFFFFF),
            borderRadius: BorderRadius.circular(14),
            onPressed: action,
            child: Text(
              label,
              style: const TextStyle(
                color: CupertinoColors.black,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (device != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: _PcSwitch(tv: device!),
            ),
        ],
      ),
    );
  }

  Widget _remote(Device d, TvState tv) {
    final status = tv.isOn == false
        ? 'En veille'
        : tv.volume != null
        ? 'Volume ${tv.volume}${tv.muted == true ? ' · muet' : ''}'
        : 'Connectée';
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                status,
                style: const TextStyle(
                  color: CupertinoColors.systemGrey,
                  fontSize: 14,
                ),
              ),
            ),
            _RoundKey(
              size: 48,
              color: tv.isOn == false ? _key : CupertinoColors.systemRed,
              onTap: () => _press(TvKey.power),
              child: const Icon(
                CupertinoIcons.power,
                color: CupertinoColors.white,
                size: 22,
              ),
            ),
          ],
        ),
        _PcSwitch(tv: d),
        const SizedBox(height: 18),
        Center(child: _DPad(onKey: _press)),
        const SizedBox(height: 26),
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
          ],
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _Rocker(
              label: 'VOL',
              up: () => _press(TvKey.volumeUp),
              down: () => _press(TvKey.volumeDown),
              upIcon: CupertinoIcons.plus,
              downIcon: CupertinoIcons.minus,
            ),
            Column(
              children: [
                _RoundKey(
                  onTap: () => _press(TvKey.mute),
                  child: Icon(
                    tv.muted == true
                        ? CupertinoIcons.speaker_slash_fill
                        : CupertinoIcons.speaker_fill,
                    color: CupertinoColors.white,
                  ),
                ),
                const SizedBox(height: 14),
                _RoundKey(
                  onTap: _sources,
                  child: const Icon(
                    CupertinoIcons.rectangle_on_rectangle,
                    color: CupertinoColors.white,
                  ),
                ),
              ],
            ),
            _Rocker(
              label: 'CH',
              up: () => _press(TvKey.channelUp),
              down: () => _press(TvKey.channelDown),
              upIcon: CupertinoIcons.chevron_up,
              downIcon: CupertinoIcons.chevron_down,
            ),
          ],
        ),
        const SizedBox(height: 28),
        const Text(
          'APPLICATIONS',
          style: TextStyle(
            color: CupertinoColors.systemGrey,
            fontSize: 12,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final a in _apps)
              CupertinoButton(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                color: a.$3,
                borderRadius: BorderRadius.circular(12),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  guard(context, () => store.tvApp(d, a.$2));
                },
                child: Text(
                  a.$1,
                  style: const TextStyle(
                    color: CupertinoColors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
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
      minimumSize: const Size(64, 56),
      onPressed: f,
      child: SizedBox(
        width: 64,
        height: 56,
        child: Icon(i, color: CupertinoColors.white),
      ),
    );
    return Container(
      width: 64,
      decoration: BoxDecoration(
        color: _key,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        children: [
          half(upIcon, up),
          Text(
            label,
            style: const TextStyle(
              color: CupertinoColors.systemGrey,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          half(downIcon, down),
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
