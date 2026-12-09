import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/agent_client.dart';
import '../store.dart';
import 'common.dart';

/// Choix du son, comme le menu Son du Mac : sorties audio, puis appareils
/// Bluetooth (AirPods, manette) à connecter d'un appui.
Future<void> showSoundSheet(BuildContext context, Device pc) {
  final s = context.read<HomeStore>();
  s.loadAudio(pc).catchError((_) {});
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (_) => ChangeNotifierProvider.value(
      value: s,
      child: _SoundSheet(pc: pc),
    ),
  );
}

class _SoundSheet extends StatefulWidget {
  final Device pc;
  const _SoundSheet({required this.pc});

  @override
  State<_SoundSheet> createState() => _SoundSheetState();
}

class _SoundSheetState extends State<_SoundSheet> {
  String? busy; // id de la ligne en cours

  Future<void> _do(String id, Future<void> Function() action) async {
    if (busy != null) return;
    haptic();
    setState(() => busy = id);
    try {
      await action();
    } catch (e) {
      if (mounted) await showMessage(context, 'Son', '$e');
    } finally {
      if (mounted) setState(() => busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final a = s.audio[widget.pc.id];
    // Les AirPods déjà connectés apparaissent dans les sorties : pas en double.
    final names = {
      for (final o in a?.outputs ?? const []) o.name.toLowerCase(),
    };
    final bluetooth = [
      for (final b in a?.bluetooth ?? const <BtDevice>[])
        if (!(b.connected &&
            names.any((n) => n.contains(b.name.toLowerCase()))))
          b,
    ];
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + bottom),
      decoration: const BoxDecoration(
        color: Color(0xFF1C1C1E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0x55FFFFFF),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Son',
              style: TextStyle(
                color: CupertinoColors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (a == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: CupertinoActivityIndicator(),
              )
            else ...[
              for (final o in a.outputs)
                _Line(
                  icon: _iconFor(o.name),
                  label: o.name,
                  selected: o.isDefault,
                  busy: busy == o.id,
                  onTap: () =>
                      _do(o.id, () => s.setAudioOutput(widget.pc, o.id)),
                ),
              if (bluetooth.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(height: 0.5, color: const Color(0x22FFFFFF)),
                const SizedBox(height: 10),
                for (final b in bluetooth)
                  _Line(
                    icon: b.kind == 'controller'
                        ? CupertinoIcons.gamecontroller_fill
                        : CupertinoIcons.headphones,
                    label: b.name,
                    detail: b.connected ? 'Connecté' : null,
                    selected: b.connected,
                    busy: busy == b.address,
                    onTap: () {
                      if (b.kind == 'controller' && !b.connected) {
                        showMessage(
                          context,
                          b.name,
                          'Appuie sur le bouton PS de la manette : elle se connecte toute seule.',
                        );
                        return;
                      }
                      _do(
                        b.address,
                        () =>
                            s.setBluetooth(widget.pc, b.address, !b.connected),
                      );
                    },
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  IconData _iconFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('airpods') || n.contains('casque') || n.contains('head')) {
      return CupertinoIcons.headphones;
    }
    if (n.contains('tv') || n.contains('hdmi') || n.contains('display')) {
      return CupertinoIcons.tv;
    }
    return CupertinoIcons.speaker_2_fill;
  }
}

class _Line extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? detail;
  final bool selected;
  final bool busy;
  final VoidCallback onTap;
  const _Line({
    required this.icon,
    required this.label,
    required this.selected,
    required this.busy,
    required this.onTap,
    this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? CupertinoColors.white
                    : const Color(0x22FFFFFF),
              ),
              child: Icon(
                icon,
                size: 18,
                color: selected ? CupertinoColors.black : CupertinoColors.white,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: CupertinoColors.white,
                      fontSize: 16,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      style: const TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 13,
                      ),
                    ),
                ],
              ),
            ),
            if (busy) const CupertinoActivityIndicator(),
          ],
        ),
      ),
    );
  }
}
