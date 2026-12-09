import 'theme.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import 'common.dart';
import 'home_page.dart';

/// « Qui es-tu ? » : choix du compte, au premier lancement ou depuis Maison.
class ProfilePickerPage extends StatelessWidget {
  const ProfilePickerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    return AppScaffold(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                Image.asset('assets/lhouse-glyph.png', width: 56, height: 56),
                const SizedBox(height: 22),
                const Text(
                  'Qui es-tu ?',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: CupertinoColors.white,
                  ),
                ),
                const SizedBox(height: 36),
                Wrap(
                  spacing: 28,
                  runSpacing: 26,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final p in s.profiles)
                      GestureDetector(
                        onTap: () {
                          haptic();
                          s.selectProfile(p.id);
                          Navigator.of(
                            context,
                            rootNavigator: true,
                          ).popUntil((r) => r.isFirst);
                        },
                        child: SizedBox(
                          width: 88,
                          child: Column(
                            children: [
                              Avatar(
                                profile: p,
                                size: 80,
                                selected: p.id == s.currentProfileId,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                p.name,
                                style: const TextStyle(
                                  color: CupertinoColors.white,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 40),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 12,
                  ),
                  color: kSurface,
                  borderRadius: BorderRadius.circular(22),
                  onPressed: () => Navigator.of(
                    context,
                  ).push(CupertinoPageRoute(builder: (_) => const HomePage())),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.square_grid_2x2,
                        size: 18,
                        color: CupertinoColors.white,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Voir tous les appareils',
                          style: TextStyle(
                            color: CupertinoColors.white,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bouton rond du compte, en haut à gauche des onglets : ouvre « Qui es-tu ? ».
class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<HomeStore>().profile;
    if (p == null || ModalRoute.of(context)?.canPop == true) {
      return const SizedBox.shrink();
    }
    return GestureDetector(
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        CupertinoPageRoute(
          fullscreenDialog: true,
          builder: (_) => const ProfilePickerPage(),
        ),
      ),
      child: Center(widthFactor: 1, child: Avatar(profile: p, size: 30)),
    );
  }
}

class Avatar extends StatelessWidget {
  final Profile profile;
  final double size;
  final bool selected;
  const Avatar({
    super.key,
    required this.profile,
    this.size = 32,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4A4B50), Color(0xFF232428)],
        ),
        border: Border.all(
          color: selected ? CupertinoColors.white : const Color(0x33FFFFFF),
          width: selected ? 2 : 1,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        profile.initial,
        style: TextStyle(
          color: CupertinoColors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
