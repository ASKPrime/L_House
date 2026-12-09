import 'package:cupertino_ui/cupertino_ui.dart';

/// Thème sombre nuancé : fond en dégradé discret, surfaces translucides.
const kBase = Color(0xFF0D0D10);
const kBar = Color(0xCC111114);
const kSurface = Color(0x12FFFFFF);
const kSurfaceHi = Color(0x24FFFFFF);
const kBorder = Color(0x14FFFFFF);
const kSecondary = Color(0xFF8E8E93);

class AppBackground extends StatelessWidget {
  const AppBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF23252B), Color(0xFF131418), Color(0xFF0A0A0C)],
          stops: [0, 0.45, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.6, -1.1),
            radius: 1.2,
            colors: [Color(0x1AFFFFFF), Color(0x00FFFFFF)],
          ),
        ),
        child: SizedBox.expand(),
      ),
    );
  }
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
