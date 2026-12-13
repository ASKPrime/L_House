import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import 'common.dart';
import 'navigation.dart';
import 'profile_page.dart';
import 'scenes.dart';
import 'settings_page.dart';
import 'share_page.dart';

/// Onglet « Maison » : toutes les pièces et tous les appareils.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final p = s.profile;

    return LargeTitlePage(
      title: 'Maison',
      onRefresh: s.refreshAll,
      // Pile ouverte depuis la page des comptes : bouton retour standard.
      leading: p == null || ModalRoute.of(context)?.canPop == true
          ? null
          : GestureDetector(
              onTap: () => Navigator.of(context, rootNavigator: true).push(
                CupertinoPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => const ProfilePickerPage(),
                ),
              ),
              child: Center(
                widthFactor: 1,
                child: Avatar(profile: p, size: 30),
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(
              context,
            ).push(CupertinoPageRoute(builder: (_) => const SharePage())),
            child: const Icon(
              CupertinoIcons.arrow_up_arrow_down_circle,
              color: CupertinoColors.systemGrey,
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(
              context,
            ).push(CupertinoPageRoute(builder: (_) => const SettingsPage())),
            child: const Icon(
              CupertinoIcons.gear_alt,
              color: CupertinoColors.systemGrey,
            ),
          ),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            child: Text(
              '${s.onlineCount} sur ${s.devices.length} en ligne',
              style: const TextStyle(fontSize: 15, color: Color(0xFF8E8E93)),
            ),
          ),
        ),
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 14),
            child: SceneRow(),
          ),
        ),
        for (final r in s.rooms)
          if (s.inRoom(r.id).isNotEmpty) ...[
            SliverToBoxAdapter(child: SectionTitle(r.name)),
            TileGrid(
              devices: s.inRoom(r.id),
              onOpen: (d) => openDevice(context, d),
            ),
          ],
      ],
    );
  }
}
