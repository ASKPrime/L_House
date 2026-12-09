import 'theme.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import 'common.dart';
import 'navigation.dart';

class RoomPage extends StatelessWidget {
  final String roomId;
  const RoomPage({super.key, required this.roomId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final room = s.room(roomId);
    if (room == null) return const AppScaffold(child: SizedBox());
    final devs = s.inRoom(roomId);
    return LargeTitlePage(
      title: room.name,
      onRefresh: () => Future.wait(devs.map(s.refresh)),
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        if (devs.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Aucun appareil dans cette pièce. Déplace-en un depuis Réglages.',
                style: TextStyle(
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
              ),
            ),
          )
        else
          TileGrid(devices: devs, onOpen: (d) => openDevice(context, d)),
      ],
    );
  }
}
