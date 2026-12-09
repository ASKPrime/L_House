import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import 'common.dart';
import 'device_edit_page.dart';

class ComputerPage extends StatelessWidget {
  final String deviceId;
  const ComputerPage({super.key, required this.deviceId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final d = s.device(deviceId);
    if (d == null) return const CupertinoPageScaffold(child: SizedBox());
    final st = s.status[d.id] ?? OnlineStatus.unknown;
    final online = st == OnlineStatus.online;
    final isMac = d.model.toLowerCase().contains('mac');

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        middle: Text(d.name),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => openEditor(context, d),
          child: const Text('Modifier'),
        ),
      ),
      child: SafeArea(
        child: ListView(
          children: [
            const SizedBox(height: 24),
            Center(
              child: Icon(
                isMac
                    ? CupertinoIcons.device_laptop
                    : CupertinoIcons.desktopcomputer,
                size: 88,
                color: online
                    ? CupertinoColors.systemIndigo
                    : CupertinoColors.systemGrey,
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatusDot(st),
                  const SizedBox(width: 6),
                  Text(
                    statusText(s, d),
                    style: TextStyle(
                      color: CupertinoColors.secondaryLabel.resolveFrom(
                        context,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (d.model.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Center(
                  child: Text(
                    d.model,
                    style: TextStyle(
                      fontSize: 13,
                      color: CupertinoColors.tertiaryLabel.resolveFrom(context),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: CupertinoButton.filled(
                borderRadius: BorderRadius.circular(14),
                onPressed: online
                    ? null
                    : () {
                        if (d.mac.isEmpty) {
                          showMessage(
                            context,
                            'Adresse MAC manquante',
                            'Renseigne l\'adresse MAC de l\'ordinateur (Modifier) et active le Wake-on-LAN dans son BIOS.',
                          );
                          return;
                        }
                        haptic();
                        guard(context, () async {
                          await s.wake(d);
                          if (context.mounted) {
                            await showMessage(
                              context,
                              'Signal envoyé',
                              'L\'ordinateur devrait démarrer dans quelques secondes.',
                            );
                          }
                          await Future.delayed(const Duration(seconds: 20));
                          await s.refresh(d);
                        });
                      },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(CupertinoIcons.power, size: 20),
                    const SizedBox(width: 8),
                    Text(online ? 'Déjà allumé' : 'Allumer'),
                  ],
                ),
              ),
            ),
            CupertinoListSection.insetGrouped(
              header: const Text('BIENTÔT, AVEC L\'AGENT'),
              footer: const Text(
                'Ces commandes demandent un petit programme installé sur l\'ordinateur. Il arrive à l\'étape suivante.',
              ),
              children: const [
                _Soon(CupertinoIcons.power, 'Éteindre'),
                _Soon(CupertinoIcons.arrow_clockwise, 'Redémarrer'),
                _Soon(CupertinoIcons.moon_fill, 'Mettre en veille'),
                _Soon(
                  CupertinoIcons.rectangle_on_rectangle,
                  'Écran et contrôle à distance',
                ),
                _Soon(
                  CupertinoIcons.speedometer,
                  'Performances (CPU, GPU, RAM)',
                ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              header: const Text('RÉSEAU'),
              children: [
                CupertinoListTile(
                  title: const Text('Adresse IP'),
                  additionalInfo: Text(d.ip.isEmpty ? '—' : d.ip),
                ),
                CupertinoListTile(
                  title: const Text('Adresse MAC'),
                  additionalInfo: Text(d.mac.isEmpty ? '—' : d.mac),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Soon extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Soon(this.icon, this.label);
  @override
  Widget build(BuildContext context) {
    final c = CupertinoColors.tertiaryLabel.resolveFrom(context);
    return CupertinoListTile(
      leading: Icon(icon, color: c),
      title: Text(label, style: TextStyle(color: c)),
    );
  }
}
