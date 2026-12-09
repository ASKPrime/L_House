import 'package:cupertino_ui/cupertino_ui.dart';

import 'splash.dart';

/// Thème sombre nuancé : fond en dégradé discret, surfaces translucides.
const kBase = Color(0xFF141416);
const kBar = Color(0xB32C2C30); // haut du dégradé, translucide
const kSurface = Color(0x12FFFFFF);
const kSurfaceHi = Color(0x24FFFFFF);
const kBorder = Color(0x14FFFFFF);
const kSecondary = Color(0xFF8E8E93);

class AppBackground extends StatelessWidget {
  const AppBackground({super.key});

  @override
  Widget build(BuildContext context) => const LogoBackground();
}

/// CupertinoPageScaffold avec le fond de l'application.
class AppScaffold extends StatelessWidget {
  final ObstructingPreferredSizeWidget? navigationBar;
  final Widget child;
  final Color? backgroundColor; // ignoré : gardé pour la compatibilité
  const AppScaffold({
    super.key,
    this.navigationBar,
    required this.child,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: kBase,
      navigationBar: navigationBar,
      child: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          child,
        ],
      ),
    );
  }
}
