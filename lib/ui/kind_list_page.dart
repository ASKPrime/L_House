import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import 'add_device.dart';
import 'common.dart';
import 'navigation.dart';

/// Onglets « Télévisions », « Éclairage » et « Ordinateurs ».
class KindListPage extends StatelessWidget {
  final DeviceKind kind;
  final String title;
  const KindListPage({super.key, required this.kind, required this.title});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final devs = s.ofKind(kind);
    return LargeTitlePage(
      title: title,
      onRefresh: () => Future.wait(devs.map(s.refresh)),
      trailing: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () => showAddDevice(context, kind),
        child: const Icon(CupertinoIcons.add),
      ),
      slivers: [
        for (final r in s.rooms)
          if (devs.any((d) => d.roomId == r.id))
            SliverToBoxAdapter(
              child: CupertinoListSection.insetGrouped(
                header: Text(r.name.toUpperCase()),
                children: [
                  for (final d in devs.where((d) => d.roomId == r.id))
                    _Row(device: d),
                ],
              ),
            ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  final Device device;
  const _Row({required this.device});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final online = s.status[device.id] == OnlineStatus.online;
    Widget? trailing;
    if (device.kind == DeviceKind.light && online) {
      trailing = CupertinoSwitch(
        value: s.lightState(device).on,
        onChanged: (v) => guard(context, () => s.setLight(device, on: v)),
      );
    }
    return CupertinoListTile(
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
      leading: IconBadge(
        kindIcon(device.kind),
        online ? kindColor(device.kind) : CupertinoColors.systemGrey,
        size: 34,
      ),
      leadingSize: 34,
      title: Text(device.name),
      subtitle: Row(
        children: [
          StatusDot(s.status[device.id] ?? OnlineStatus.unknown),
          const SizedBox(width: 6),
          Flexible(
            child: Text(statusText(s, device), overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      additionalInfo: device.model.isEmpty ? null : null,
      trailing: trailing ?? const CupertinoListTileChevron(),
      onTap: () => openDevice(context, device),
    );
  }
}
