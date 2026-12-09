import 'theme.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/discovery.dart';
import '../net/govee.dart';
import '../store.dart';
import 'common.dart';
import 'device_edit_page.dart';

/// Ajoute un appareil : recherche automatique pour les TV et les LED Govee,
/// saisie manuelle pour les ordinateurs (ou si rien n'est trouvé).
Future<void> showAddDevice(BuildContext context, DeviceKind kind) async {
  final s = context.read<HomeStore>();
  if (kind == DeviceKind.computer) {
    final d = await s.addDevice(kind, name: 'Nouvel ordinateur');
    if (context.mounted) openEditor(context, d);
    return;
  }
  final picked = await Navigator.of(context).push<(String, String)?>(
    CupertinoPageRoute(builder: (_) => _SearchPage(kind: kind)),
  );
  if (picked == null || !context.mounted) return;
  final d = await s.addDevice(kind, name: picked.$1, ip: picked.$2);
  if (context.mounted) openEditor(context, d);
}

class _SearchPage extends StatefulWidget {
  final DeviceKind kind;
  const _SearchPage({required this.kind});
  @override
  State<_SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<_SearchPage> {
  List<(String, String)> results = [];
  bool searching = true;

  @override
  void initState() {
    super.initState();
    _search();
  }

  Future<void> _search() async {
    setState(() => searching = true);
    List<(String, String)> r;
    try {
      if (widget.kind == DeviceKind.tv) {
        r = (await discoverAndroidTvs()).map((t) => (t.name, t.ip)).toList();
      } else {
        r = (await GoveeLan.instance.scan())
            .map((g) => ('Govee ${g.sku}', g.ip))
            .toList();
      }
    } catch (_) {
      r = [];
    }
    if (mounted) {
      setState(() {
        results = r;
        searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final known = context.watch<HomeStore>().devices.map((d) => d.ip).toSet();
    final what = widget.kind == DeviceKind.tv
        ? 'TV Google TV / Android TV'
        : 'lumières Govee';
    return AppScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text('Ajouter : ${widget.kind.label.toLowerCase()}'),
      ),
      child: SafeArea(
        child: ListView(
          children: [
            CupertinoListSection.insetGrouped(
              backgroundColor: const Color(0x00000000),
              header: Text(
                '${what[0].toUpperCase()}${what.substring(1)} trouvées',
              ),
              footer: Text(
                widget.kind == DeviceKind.tv
                    ? 'La TV doit être allumée (ou en veille réseau).'
                    : 'Active « LAN Control » dans l\'app Govee Home. Sur iPhone, la recherche automatique peut être bloquée : ajoute alors l\'appareil avec son adresse IP.',
              ),
              children: [
                if (searching)
                  const CupertinoListTile(
                    leading: CupertinoActivityIndicator(),
                    title: Text('Recherche sur le réseau…'),
                  )
                else if (results.isEmpty)
                  const CupertinoListTile(title: Text('Rien trouvé'))
                else
                  for (final r in results)
                    CupertinoListTile(
                      leading: IconBadge(
                        kindIcon(widget.kind),
                        kindColor(widget.kind),
                      ),
                      title: Text(r.$1),
                      subtitle: Text(r.$2),
                      additionalInfo: known.contains(r.$2)
                          ? const Text('Déjà ajouté')
                          : null,
                      trailing: const CupertinoListTileChevron(),
                      onTap: () => Navigator.pop(context, r),
                    ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              backgroundColor: const Color(0x00000000),
              children: [
                CupertinoListTile(
                  leading: const Icon(CupertinoIcons.arrow_clockwise),
                  title: const Text('Relancer la recherche'),
                  onTap: searching ? null : _search,
                ),
                CupertinoListTile(
                  leading: const Icon(CupertinoIcons.pencil),
                  title: const Text('Ajouter avec l\'adresse IP'),
                  onTap: () => Navigator.pop(context, (widget.kind.label, '')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
