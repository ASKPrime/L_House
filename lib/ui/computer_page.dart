import 'theme.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/agent_client.dart';
import '../store.dart';
import 'common.dart';
import 'profile_page.dart';
import 'device_edit_page.dart';
import 'live_screen.dart';
import 'remote_desktop_page.dart';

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
                      isMac
                          ? Icon(
                              CupertinoIcons.device_laptop,
                              size: 64,
                              color: online
                                  ? CupertinoColors.white
                                  : const Color(0xFF3A3A3C),
                            )
                          : _MonitorsHero(
                              pc: d,
                              displays: online ? displays : null,
                              onOpen: (id) => _connect(d, id),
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
                      if (online && agent) ...[
                        const _Header('Écrans'),
                        if (displays == null && agentError == null)
                          const Padding(
                            padding: EdgeInsets.all(20),
                            child: CupertinoActivityIndicator(),
                          ),
                        if (agentError != null)
                          _Pad(
                            Text(
                              agentError,
                              style: const TextStyle(
                                color: CupertinoColors.systemRed,
                              ),
                            ),
                          ),
                        for (final disp in displays ?? const <PcDisplay>[])
                          _DisplayCard(
                            pc: d,
                            display: disp,
                            onMode: () => _pickMode(d, disp),
                          ),
                        const _Header('Alimentation'),
                        _Pad(
                          Row(
                            children: [
                              _PowerButton(
                                CupertinoIcons.lock_fill,
                                'Verrouiller',
                                () =>
                                    guard(context, () => s.pcPower(d, 'lock')),
                              ),
                              _PowerButton(
                                CupertinoIcons.moon_fill,
                                'Veille',
                                () => _confirmPower(
                                  d,
                                  'sleep',
                                  'Mettre en veille',
                                ),
                              ),
                              _PowerButton(
                                CupertinoIcons.arrow_clockwise,
                                'Redémarrer',
                                () => _confirmPower(d, 'restart', 'Redémarrer'),
                              ),
                              _PowerButton(
                                CupertinoIcons.power,
                                'Éteindre',
                                () => _confirmPower(d, 'shutdown', 'Éteindre'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (online && !agent && !isMac) _AgentSetup(device: d),
                      if (isMac)
                        const _Pad(
                          Text(
                            'Le contrôle du Mac (écran, veille, extinction) arrive avec l\'agent macOS.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _grey),
                          ),
                        ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ],
              ),
            ),
            if (!isMac)
              _BottomButton(
                label: !online ? 'Allumer' : 'Se connecter au PC',
                icon: !online
                    ? CupertinoIcons.power
                    : CupertinoIcons.rectangle_on_rectangle,
                onTap: () {
                  haptic();
                  if (!online) {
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

  void _connect(Device d, String? displayId) {
    final s = context.read<HomeStore>();
    if (!s.hasAgent(d)) {
      showMessage(
        context,
        'Agent requis',
        'Installe MaisonAgent.exe sur le PC puis saisis son code (menu ⋯) pour voir et contrôler l\'écran.',
      );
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
  final void Function(String? id) onOpen;
  const _MonitorsHero({
    required this.pc,
    required this.displays,
    required this.onOpen,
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
              !tvIds.contains(d.id),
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
            (null, const Rect.fromLTWH(0, 420, 2560, 1440)), // 27" horizontal
            (null, const Rect.fromLTWH(2560, 0, 1080, 1920)), // 24" vertical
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
                    child: GestureDetector(
                      onTap: disp == null ? null : () => onOpen(disp.id),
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
                        child: disp == null
                            ? Center(
                                child: Text(
                                  r.width > r.height ? '27"' : '24"',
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
                                      fps: 6,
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
    padding: const EdgeInsets.fromLTRB(24, 18, 20, 10),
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

class _DisplayCard extends StatelessWidget {
  final Device pc;
  final PcDisplay display;
  final VoidCallback onMode;
  const _DisplayCard({
    required this.pc,
    required this.display,
    required this.onMode,
  });

  @override
  Widget build(BuildContext context) {
    final s = context.read<HomeStore>();
    final tv = s.devices
        .where(
          (t) =>
              t.kind == DeviceKind.tv &&
              t.pcId == pc.id &&
              t.pcDisplayId == display.id,
        )
        .firstOrNull;
    return _Pad(
      GestureDetector(
        onTap: display.active && display.modes.isNotEmpty ? onMode : null,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Icon(
                tv != null ? CupertinoIcons.tv : CupertinoIcons.desktopcomputer,
                color: display.active
                    ? CupertinoColors.white
                    : const Color(0xFF48484A),
                size: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tv?.name ?? display.name,
                      style: const TextStyle(
                        color: CupertinoColors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      display.active
                          ? [
                              display.resolution,
                              display.connection,
                              if (display.primary) 'principal',
                            ].where((e) => e.isNotEmpty).join(' · ')
                          : 'Déconnecté · ${display.connection}',
                      style: const TextStyle(color: _grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              CupertinoSwitch(
                value: display.active,
                activeTrackColor: CupertinoColors.activeGreen,
                onChanged: (v) {
                  haptic();
                  guard(
                    context,
                    () => tv != null
                        ? s.setTvShowsPc(tv, v)
                        : s.setDisplay(pc, display.id, v),
                  );
                },
              ),
            ],
          ),
        ),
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
  const _AgentSetup({required this.device});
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
            const Text(
              'Installer l\'agent sur ce PC',
              style: TextStyle(
                color: CupertinoColors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Pour gérer les écrans, la résolution et l\'extinction : lance MaisonAgent.exe --install en administrateur sur le PC, puis saisis le code affiché.',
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
