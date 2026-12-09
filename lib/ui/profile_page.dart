import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import 'common.dart';

/// « Qui es-tu ? » : choix du compte, au premier lancement ou depuis Maison.
class ProfilePickerPage extends StatelessWidget {
  const ProfilePickerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    return CupertinoPageScaffold(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                const Text(
                  'Qui es-tu ?',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: CupertinoColors.white,
                  ),
                ),
                const SizedBox(height: 40),
                Wrap(
                  spacing: 28,
                  runSpacing: 28,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final p in s.profiles)
                      GestureDetector(
                        onTap: () {
                          haptic();
                          s.selectProfile(p.id);
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          }
                        },
                        child: SizedBox(
                          width: 92,
                          child: Column(
                            children: [
                              Avatar(profile: p, size: 84),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  final Profile profile;
  final double size;
  const Avatar({super.key, required this.profile, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color(profile.color),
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
