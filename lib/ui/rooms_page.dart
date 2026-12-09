import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import 'common.dart';
import 'room_page.dart';
import 'settings_page.dart';

class RoomsPage extends StatelessWidget {
  const RoomsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    return LargeTitlePage(
      title: 'Pièces',
      onRefresh: s.refreshAll,
      trailing: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () => addRoomDialog(context),
        child: const Icon(CupertinoIcons.add),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 360,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              mainAxisExtent: 128,
            ),
            delegate: SliverChildListDelegate([
              for (final r in s.rooms) _RoomCard(room: r),
            ]),
          ),
        ),
      ],
    );
  }
}

class _RoomCard extends StatelessWidget {
  final Room room;
  const _RoomCard({required this.room});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final devs = s.inRoom(room.id);
    final active = devs.where((d) => isActive(s, d)).length;
    return GestureDetector(
      onTap: () => Navigator.of(context)
          .push(CupertinoPageRoute(builder: (_) => RoomPage(roomId: room.id))),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF5E5CE6), Color(0xFF0A84FF)],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(roomIcon(room), color: CupertinoColors.white, size: 26),
            const Spacer(),
            Text(
              room.name,
              style: const TextStyle(
                color: CupertinoColors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${devs.length} appareil${devs.length > 1 ? 's' : ''} · $active actif${active > 1 ? 's' : ''}',
              style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
