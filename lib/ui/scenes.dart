import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import 'common.dart';

/// Applis proposées pour la soirée (YouTube en premier).
const eveningApps = [
  ('YouTube', 'https://www.youtube.com'),
  ('Netflix', 'https://www.netflix.com/title'),
  ('Spotify', 'https://open.spotify.com'),
  ('Prime Video', 'https://app.primevideo.com'),
  ('Disney+', 'https://www.disneyplus.com'),
];

/// Scènes en un geste, en haut de l'onglet Maison.
class SceneRow extends StatefulWidget {
  const SceneRow({super.key});

  @override
  State<SceneRow> createState() => _SceneRowState();
}

class _SceneRowState extends State<SceneRow> {
  String? busy;

  Future<void> _run(String name, Future<List<String>> Function() action) async {
    if (busy != null) return;
    HapticFeedback.lightImpact();
    setState(() => busy = name);
    try {
      final problems = await action();
      if (problems.isNotEmpty && mounted) {
        await showMessage(context, name, problems.join('\n'));
      }
    } catch (e) {
      if (mounted) await showMessage(context, name, '$e');
    } finally {
      if (mounted) setState(() => busy = null);
    }
  }

  Future<void> _evening() async {
    final s = context.read<HomeStore>();
    final link = await showCupertinoModalPopup<String?>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Soirée'),
        message: const Text('Lumières tamisées et TV allumée sur…'),
        actions: [
          for (final (name, link) in eveningApps)
            CupertinoActionSheetAction(
              isDefaultAction: name == 'YouTube',
              onPressed: () => Navigator.pop(ctx, link),
              child: Text(name),
            ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Juste la TV allumée'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Annuler'),
        ),
      ),
    );
    if (link == null) return;
    await _run('Soirée', () => s.sceneEvening(link.isEmpty ? null : link));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final pc = s
        .ofKind(DeviceKind.computer)
        .where((d) => s.hasAgent(d) && s.linkedTv(d) != null)
        .firstOrNull;
    Future<List<String>> mode(String m) async {
      await s.applyPcMode(pc!, m);
      return const [];
    }

    final scenes = <(String, IconData, VoidCallback)>[
      ('Soirée', CupertinoIcons.moon_stars_fill, _evening),
      if (pc != null) ...[
        (
          'Mode jeu',
          CupertinoIcons.gamecontroller_fill,
          () => _run('Mode jeu', () => mode('gaming')),
        ),
        (
          'Bureau',
          CupertinoIcons.desktopcomputer,
          () => _run('Bureau', () => mode('desk')),
        ),
        ('TV seule', CupertinoIcons.tv, () => _run('TV seule', () => mode('tv'))),
      ],
      (
        'Tout éteindre',
        CupertinoIcons.power,
        () => _run('Tout éteindre', s.sceneAllOff),
      ),
    ];
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final (name, icon, onTap) in scenes)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0x1FFFFFFF),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      busy == name
                          ? const CupertinoActivityIndicator(radius: 8)
                          : Icon(
                              icon,
                              size: 18,
                              color: CupertinoColors.white,
                            ),
                      const SizedBox(width: 8),
                      Text(
                        name,
                        style: const TextStyle(
                          color: CupertinoColors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
