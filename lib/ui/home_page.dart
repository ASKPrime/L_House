import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import 'common.dart';
import 'navigation.dart';
import 'room_page.dart';
import 'settings_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 6 || h >= 22) return 'Bonne nuit';
    if (h < 18) return 'Bonjour';
    return 'Bonsoir';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final favorites = s.devices.where((d) => d.favorite).toList();
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);

    return LargeTitlePage(
      title: 'Maison',
      onRefresh: s.refreshAll,
      trailing: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () =>
            Navigator.of(context)
                .push(CupertinoPageRoute(builder: (_) => const SettingsPage())),
        child: const Icon(CupertinoIcons.gear_alt),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              '${_greeting()} · ${s.onlineCount} appareil${s.onlineCount > 1 ? 's' : ''} en ligne sur ${s.devices.length}',
              style: TextStyle(fontSize: 15, color: secondary),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 92,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              children: [
                for (final r in s.rooms)
                  _RoomChip(
                    icon: roomIcon(r),
                    name: r.name,
                    count: s.inRoom(r.id).length,
                    onTap: () => Navigator.of(context).push(
                      CupertinoPageRoute(
                        builder: (_) => RoomPage(roomId: r.id),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SectionTitle('Favoris')),
        if (favorites.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Ajoute des favoris depuis la fiche d\'un appareil.',
                style: TextStyle(color: secondary),
              ),
            ),
          )
        else
          TileGrid(devices: favorites, onOpen: (d) => openDevice(context, d)),
        for (final r in s.rooms)
          if (s.inRoom(r.id).any((d) => !d.favorite)) ...[
            SliverToBoxAdapter(child: SectionTitle(r.name)),
            TileGrid(
              devices: s.inRoom(r.id).where((d) => !d.favorite).toList(),
              onOpen: (d) => openDevice(context, d),
            ),
          ],
      ],
    );
  }
}

class _RoomChip extends StatelessWidget {
  final IconData icon;
  final String name;
  final int count;
  final VoidCallback onTap;
  const _RoomChip({
    required this.icon,
    required this.name,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
              context,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: CupertinoColors.systemOrange),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: CupertinoColors.label.resolveFrom(context),
                    ),
                  ),
                  Text(
                    '$count appareil${count > 1 ? 's' : ''}',
                    style: TextStyle(
                      fontSize: 12,
                      color: CupertinoColors.secondaryLabel.resolveFrom(
                        context,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
