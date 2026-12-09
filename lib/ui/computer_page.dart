import 'theme.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/agent_client.dart';
import '../local_agent.dart';
import '../store.dart';
import 'common.dart';
import 'profile_page.dart';
import 'device_edit_page.dart';
import 'device_screens.dart';
import 'live_screen.dart';
import 'remote_desktop_page.dart';
import 'sound_sheet.dart';

const _card = kSurface;
const _grey = Color(0xFF8E8E93);

class ComputerPage extends StatefulWidget {
  final String deviceId;
  const ComputerPage({super.key, required this.deviceId});

  @override
  State<ComputerPage> createState() => _ComputerPageState();
}

class _ComputerPageState extends State<ComputerPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = context.read<HomeStore>();
      final d = s.device(widget.deviceId);
      if (d != null) s.refresh(d);
    });
  }

  Future<void> _confirmPower(Device d, String action, String label) async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text('$label ${d.name} ?'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await guard(context, () => context.read<HomeStore>().pcPower(d, action));
    }
  }

  void _pickMode(Device pc, PcDisplay disp) {
    final s = context.read<HomeStore>();
    final modes = disp.modes.take(14).toList();
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(disp.name),
        message: const Text('Résolution'),
        actions: [
          for (final m in modes)
            CupertinoActionSheetAction(
              isDefaultAction:
                  m.$1 == disp.width && m.$2 == disp.height && m.$3 == disp.hz,
              onPressed: () {
                Navigator.pop(ctx);
                guard(context, () => s.setDisplayMode(pc, disp.id, m));
              },
              child: Text('${m.$1} × ${m.$2} · ${m.$3} Hz'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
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
    if (d == null) return const AppScaffold(child: SizedBox());
    final st = s.status[d.id] ?? OnlineStatus.unknown;
    final online = st == OnlineStatus.online;
    final isMac = d.model.toLowerCase().contains('mac');
    final agent = s.hasAgent(d);
    final displays = s.displays[d.id];
    // On ne se pilote pas soi-même : pas de bureau à distance sur cet ordinateur.
    final isHost = hostDevice(s.devices) == d;
    final agentError = s.agentErrors[d.id];

    return AppScaffold(
      navigationBar: CupertinoNavigationBar(
        backgroundColor: kBar,
        border: null,
        leading: ModalRoute.of(context)?.canPop == true
            ? null
            : const ProfileButton(),
        middle: Text(d.name),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => openEditor(context, d),
          child: const Icon(CupertinoIcons.ellipsis_circle, color: _grey),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  CupertinoSliverRefreshControl(onRefresh: () => s.refresh(d)),
                  SliverList.list(
                    children: [
                      const SizedBox(height: 16),
                      isMac &&
                              !(online &&
                                  agent &&
                                  (displays ?? const []).any((x) => x.active))
                          ? LaptopScreen(on: online, label: d.name)
                          : _MonitorsHero(
                              pc: d,
                              displays: online ? displays : null,
                              // Pas de flux de soi-même : inutile et ça
                              // chargeait le PC (capture de son propre écran).
                              showLive: !isHost,
                            ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          StatusDot(st),
                          const SizedBox(width: 6),
                          Text(
                            statusText(s, d),
                            style: const TextStyle(color: _grey),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      ...[
                        if (agentError != null && agent && online)
                          _Pad(
                            Text(
                              agentError,
                              style: const TextStyle(
                                color: CupertinoColors.systemRed,
                              ),
                            ),
                          ),
                        if (!isMac)
                          CupertinoListSection.insetGrouped(
                            backgroundColor: const Color(0x00000000),
                            children: [_GameModeRow(pc: d)],
                          ),
                        CupertinoListSection.insetGrouped(
                          backgroundColor: const Color(0x00000000),
                          header: const Text('Écrans'),
                          footer: Text(
                            isMac
                                ? 'Touche un écran pour changer sa résolution.'
                                : 'Touche un écran allumé pour changer sa résolution.',
                            style: TextStyle(
                              color: Color(0xFF8E8E93),
                              fontSize: 13,
                            ),
                          ),
                          children: [
                            for (final disp
                                in (agent && online && displays != null)
                                    ? (isMac ? displays : s.pcMonitors(d))
                                    : _placeholderDisplays(s, d, isMac))
                              _DisplayRow(
                                pc: d,
                                canToggle: !isMac,
                                display: disp,
                                ready: agent && online && displays != null,
                                onMode: () => _pickMode(d, disp),
                                onBlocked: () => _blocked(d, online, agent),
                              ),
                          ],
                        ),
                        if (agent && online)
                          CupertinoListSection.insetGrouped(
                            backgroundColor: const Color(0x00000000),
                            children: [_SoundRow(pc: d)],
                          ),
                        const _Header('Alimentation'),
                        _Pad(
                          Row(
                            children: [
                              _PowerButton(
                                CupertinoIcons.lock_fill,
                                'Verrouiller',
                                () => _ready(d, online, agent)
                                    ? guard(context, () => s.pcPower(d, 'lock'))
                                    : null,
                              ),
                              _PowerButton(
                                CupertinoIcons.moon_fill,
                                'Veille',
                                () => _ready(d, online, agent)
                                    ? _confirmPower(
                                        d,
                                        'sleep',
                                        'Mettre en veille',
                                      )
                                    : null,
                              ),
                              _PowerButton(
                                CupertinoIcons.arrow_clockwise,
                                'Redémarrer',
                                () => _ready(d, online, agent)
                                    ? _confirmPower(d, 'restart', 'Redémarrer')
                                    : null,
                              ),
                              _PowerButton(
                                CupertinoIcons.power,
                                'Éteindre',
                                () => _ready(d, online, agent)
                                    ? _confirmPower(d, 'shutdown', 'Éteindre')
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        if (!agent) _AgentSetup(device: d, isMac: isMac),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ],
              ),
            ),
            if (!online || !isHost)
              _BottomButton(
                label: !online
                    ? 'Allumer'
                    : isMac
                    ? 'Se connecter au Mac'
                    : 'Se connecter au PC',
                icon: !online
                    ? CupertinoIcons.power
                    : CupertinoIcons.rectangle_on_rectangle,
                onTap: () {
                  haptic();
                  if (!online) {
                    if (d.mac.isEmpty && isMac) {
                      showMessage(
                        context,
                        '${d.name} est en veille',
                        'Ouvre l\'écran du Mac ou touche son clavier pour le réveiller.',
                      );
                      return;
                    }
                    if (d.mac.isEmpty) {
                      showMessage(
                        context,
                        'Adresse MAC manquante',
                        'Renseigne l\'adresse MAC (menu ⋯) et active le Wake-on-LAN dans le BIOS.',
                      );
                      return;
                    }
                    guard(context, () async {
                      await s.wake(d);
                      await Future.delayed(const Duration(seconds: 25));
                      await s.refresh(d);
                    });
                  } else {
                    _connect(d, null);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  bool _ready(Device d, bool online, bool agent) {
    if (online && agent) return true;
    _blocked(d, online, agent);
    return false;
  }

  void _blocked(Device d, bool online, bool agent) {
    if (!agent) {
      showMessage(context, 'Agent requis', _agentHint(d));
    } else {
      showMessage(
        context,
        '${d.name} est éteint',
        'Allume-le avec le bouton en bas.',
      );
    }
  }

  String _agentHint(Device d) => d.model.toLowerCase().contains('mac')
      ? 'Installe L House sur le Mac : il se relie tout seul. Depuis un autre appareil, saisis le code affiché sur le Mac dans Réglages › Ce Mac (menu ⋯ ici).'
      : 'Installe L House sur le PC : il se relie tout seul. Depuis un autre appareil, saisis le code affiché sur le PC dans Réglages › Ce PC (menu ⋯ ici).';

  List<PcDisplay> _placeholderDisplays(HomeStore s, Device pc, bool isMac) {
    if (isMac) {
      return [
        PcDisplay.fromJson(const {
          'id': 'builtin',
          'name': 'Écran intégré',
          'active': true,
          'primary': true,
          'connection': 'Interne',
        }),
      ];
    }
    return [
      PcDisplay.fromJson(const {
        'id': 'v24',
        'name': 'Écran 24" vertical',
        'active': true,
        'width': 1080,
        'height': 1920,
        'hz': 60,
        'x': 0,
        'y': 0,
        'connection': '',
      }),
      PcDisplay.fromJson(const {
        'id': 'h27',
        'name': 'Écran 27"',
        'active': true,
        'primary': true,
        'width': 2560,
        'height': 1440,
        'hz': 144,
        'x': 1080,
        'y': 240,
        'connection': '',
      }),
    ];
  }

  void _connect(Device d, String? displayId) {
    final s = context.read<HomeStore>();
    if (!s.hasAgent(d)) {
      showMessage(context, 'Agent requis', _agentHint(d));
      return;
    }
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(
        fullscreenDialog: true,
        builder: (_) => RemoteDesktopPage(pcId: d.id, displayId: displayId),
      ),
    );
  }
}

class _BottomButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _BottomButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
      child: SizedBox(
        width: double.infinity,
        child: CupertinoButton(
          color: CupertinoColors.white,
          borderRadius: BorderRadius.circular(16),
          padding: const EdgeInsets.symmetric(vertical: 15),
          onPressed: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: CupertinoColors.black, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: CupertinoColors.black,
                  fontWeight: FontWeight.w600,
                  fontSize: 17,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les écrans du PC dessinés à leur place réelle, avec leur image en direct.
/// Sans agent : silhouettes d'un 27" horizontal et d'un 24" vertical.
class _MonitorsHero extends StatelessWidget {
  final Device pc;
  final List<PcDisplay>? displays;
  final bool showLive;
  const _MonitorsHero({
    required this.pc,
    required this.displays,
    this.showLive = true,
  });

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final tvIds = s.devices
        .where((t) => t.kind == DeviceKind.tv && t.pcId == pc.id)
        .map((t) => t.pcDisplayId)
        .toSet();
    final live = (displays ?? const <PcDisplay>[])
        .where(
          (d) =>
              d.active &&
              d.width != null &&
              d.x != null &&
              !tvIds.contains(d.id) &&
              !d.looksLikeTv,
        )
        .toList();
    // Rectangles dans l'espace du bureau Windows
    final rects = live.isNotEmpty
        ? [
            for (final d in live)
              (
                d,
                Rect.fromLTWH(
                  d.x!.toDouble(),
                  d.y!.toDouble(),
                  d.width!.toDouble(),
                  d.height!.toDouble(),
                ),
              ),
          ]
        : <(PcDisplay?, Rect)>[
            (
              null,
              const Rect.fromLTWH(0, 0, 1080, 1920),
            ), // 24" vertical, à gauche
            (
              null,
              const Rect.fromLTWH(1080, 240, 2560, 1440),
            ), // 27" horizontal
          ];
    final bounds = rects
        .map((r) => r.$2)
        .reduce((a, b) => a.expandToInclude(b));

    return LayoutBuilder(
      builder: (ctx, c) {
        final maxW = c.maxWidth - 40;
        const maxH = 230.0;
        final scale = (maxW / bounds.width) < (maxH / bounds.height)
            ? maxW / bounds.width
            : maxH / bounds.height;
        final w = bounds.width * scale, h = bounds.height * scale;
        return Center(
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(
              children: [
                for (final (disp, r) in rects)
                  Positioned(
                    left: (r.left - bounds.left) * scale + 3,
                    top: (r.top - bounds.top) * scale + 3,
                    width: r.width * scale - 6,
                    height: r.height * scale - 6,
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B0B0D),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0x33FFFFFF),
                            width: 1.5,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: disp == null || !showLive
                            ? Center(
                                child: Text(
                                  disp == null
                                      ? (r.width > r.height ? '27"' : '24"')
                                      : disp.inches != null
                                      ? '${disp.inches}"'
                                      : disp.connection == 'Interne'
                                      ? pc.name
                                      : disp.name,
                                  style: const TextStyle(
                                    color: Color(0x55FFFFFF),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            : LiveScreen(
                                uri: s
                                    .agent(pc)
                                    .streamUri(
                                      disp.id,
                                      width: 480,
                                      fps: 15,
                                      quality: 55,
                                    ),
                                placeholder: const Center(
                                  child: CupertinoActivityIndicator(),
                                ),
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Pad extends StatelessWidget {
  final Widget child;
  const _Pad(this.child);
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 12), child: child);
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: CupertinoColors.white,
      ),
    ),
  );
}

class _DisplayRow extends StatelessWidget {
  final Device pc;
  final PcDisplay display;
  final bool ready;
  final bool canToggle;
  final VoidCallback onMode;
  final VoidCallback onBlocked;
  const _DisplayRow({
    required this.pc,
    required this.display,
    required this.ready,
    this.canToggle = true,
    required this.onMode,
    required this.onBlocked,
  });

  @override
  Widget build(BuildContext context) {
    final s = context.read<HomeStore>();
    final tv = s.devices
        .where(
          (t) =>
              t.kind == DeviceKind.tv &&
              t.pcId == pc.id &&
              (t.pcDisplayId == display.id ||
                  (!ready && display.name == t.name)),
        )
        .firstOrNull;
    final icon = tv != null
        ? CupertinoIcons.tv
        : display.connection == 'Interne'
        ? CupertinoIcons.device_laptop
        : display.portrait
        ? CupertinoIcons.device_phone_portrait
        : CupertinoIcons.desktopcomputer;
    final detail = display.active
        ? [
            display.resolution,
            display.connection,
            if (display.primary) 'principal',
          ].where((e) => e.isNotEmpty).join(' · ')
        : 'Éteint${display.connection.isEmpty ? '' : ' · ${display.connection}'}';
    return CupertinoListTile(
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
      leading: Icon(
        icon,
        color: display.active ? CupertinoColors.white : const Color(0xFF636366),
      ),
      title: Text(tv?.name ?? display.name),
      subtitle: Text(detail),
      onTap: !ready
          ? onBlocked
          : (display.active && display.modes.isNotEmpty ? onMode : null),
      trailing: !canToggle
          ? null
          : CupertinoSwitch(
              value: display.active,
              activeTrackColor: CupertinoColors.activeGreen,
              onChanged: (v) {
                haptic();
                if (!ready) return onBlocked();
                guard(
                  context,
                  () => tv != null
                      ? s.setTvShowsPc(tv, v)
                      : s.setDisplay(pc, display.id, v),
                );
              },
            ),
    );
  }
}

class _PowerButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _PowerButton(this.icon, this.label, this.onTap);
  @override
  Widget build(BuildContext context) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, color: CupertinoColors.white, size: 22),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(color: _grey, fontSize: 11.5)),
          ],
        ),
      ),
    ),
  );
}

class _AgentSetup extends StatelessWidget {
  final Device device;
  final bool isMac;
  const _AgentSetup({required this.device, this.isMac = false});
  @override
  Widget build(BuildContext context) {
    return _Pad(
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isMac
                  ? 'Installer l\'agent sur ce Mac'
                  : 'Installer l\'agent sur ce PC',
              style: TextStyle(
                color: CupertinoColors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isMac
                  ? 'Pour voir l\'écran, le contrôler et gérer la veille : sur le Mac, double-clique sur « Installer l\'agent sur le Mac.command » dans le dossier du projet, puis saisis le code affiché.'
                  : 'Pour gérer les écrans, la résolution et l\'extinction : installe L House sur le PC avec « L House pour Windows.exe », puis saisis le code affiché dans Réglages › CE PC.',
              style: TextStyle(color: _grey, fontSize: 14),
            ),
            const SizedBox(height: 12),
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => openEditor(context, device),
              child: const Text(
                'Saisir le code',
                style: TextStyle(color: CupertinoColors.activeBlue),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une seule ligne « Son » : sortie actuelle ; un appui ouvre le choix.
class _SoundRow extends StatefulWidget {
  final Device pc;
  const _SoundRow({required this.pc});

  @override
  State<_SoundRow> createState() => _SoundRowState();
}

class _SoundRowState extends State<_SoundRow> {
  @override
  void initState() {
    super.initState();
    final s = context.read<HomeStore>();
    if (s.audio[widget.pc.id] == null) {
      s.loadAudio(widget.pc).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final a = s.audio[widget.pc.id];
    final bt = a?.bluetooth.where((b) => b.connected && b.kind == 'audio');
    return CupertinoListTile(
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
      leading: Icon(
        bt != null && bt.isNotEmpty
            ? CupertinoIcons.headphones
            : CupertinoIcons.speaker_2_fill,
        color: CupertinoColors.white,
      ),
      title: const Text('Son'),
      additionalInfo: Text(a?.current?.name ?? ''),
      trailing: const CupertinoListTileChevron(),
      onTap: () => showSoundSheet(context, widget.pc),
    );
  }
}

/// Mode jeu : seul le 27" reste allumé, la TV s'allume sur la console.
/// Désactivé : retour au bureau (les deux écrans).
class _GameModeRow extends StatefulWidget {
  final Device pc;
  const _GameModeRow({required this.pc});

  @override
  State<_GameModeRow> createState() => _GameModeRowState();
}

class _GameModeRowState extends State<_GameModeRow> {
  bool busy = false;
  bool? wanted;

  Future<void> _set(bool on) async {
    if (busy) return;
    haptic();
    final s = context.read<HomeStore>();
    setState(() {
      busy = true;
      wanted = on;
    });
    try {
      await s.applyPcMode(widget.pc, on ? 'gaming' : 'desk');
    } catch (e) {
      if (mounted) await showMessage(context, 'Mode jeu', '$e');
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          wanted = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final on = wanted ?? s.currentPcMode(widget.pc) == 'gaming';
    return CupertinoListTile(
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
      leading: Icon(
        CupertinoIcons.gamecontroller_fill,
        color: on ? CupertinoColors.white : const Color(0xFF636366),
      ),
      title: const Text('Mode jeu'),
      onTap: () => _set(!on),
      trailing: busy
          ? const CupertinoActivityIndicator()
          : CupertinoSwitch(
              value: on,
              activeTrackColor: CupertinoColors.activeGreen,
              onChanged: _set,
            ),
    );
  }
}
