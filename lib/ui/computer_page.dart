import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/agent_client.dart';
import '../store.dart';
import 'common.dart';
import 'device_edit_page.dart';

const _card = Color(0xFF161618);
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
    if (d == null) return const CupertinoPageScaffold(child: SizedBox());
    final st = s.status[d.id] ?? OnlineStatus.unknown;
    final online = st == OnlineStatus.online;
    final isMac = d.model.toLowerCase().contains('mac');
    final agent = s.hasAgent(d);
    final displays = s.displays[d.id];
    final agentError = s.agentErrors[d.id];

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        backgroundColor: CupertinoColors.black,
        border: null,
        middle: Text(d.name),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => openEditor(context, d),
          child: const Icon(CupertinoIcons.ellipsis_circle, color: _grey),
        ),
      ),
      child: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            CupertinoSliverRefreshControl(onRefresh: () => s.refresh(d)),
            SliverList.list(
              children: [
                const SizedBox(height: 12),
                Icon(
                  isMac
                      ? CupertinoIcons.device_laptop
                      : CupertinoIcons.desktopcomputer,
                  size: 64,
                  color: online
                      ? CupertinoColors.white
                      : const Color(0xFF3A3A3C),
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
                if (!online)
                  _Pad(
                    CupertinoButton.filled(
                      color: CupertinoColors.white,
                      borderRadius: BorderRadius.circular(14),
                      onPressed: () {
                        if (d.mac.isEmpty) {
                          showMessage(
                            context,
                            'Adresse MAC manquante',
                            'Renseigne l\'adresse MAC (menu ⋯) et active le Wake-on-LAN dans le BIOS.',
                          );
                          return;
                        }
                        haptic();
                        guard(context, () async {
                          await s.wake(d);
                          await Future.delayed(const Duration(seconds: 25));
                          await s.refresh(d);
                        });
                      },
                      child: const Text(
                        'Allumer',
                        style: TextStyle(
                          color: CupertinoColors.black,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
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
                          () => guard(context, () => s.pcPower(d, 'lock')),
                        ),
                        _PowerButton(
                          CupertinoIcons.moon_fill,
                          'Veille',
                          () => _confirmPower(d, 'sleep', 'Mettre en veille'),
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
                const SizedBox(height: 40),
              ],
            ),
          ],
        ),
      ),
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
