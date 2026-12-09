import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import 'live_screen.dart';

/// Contenu d'écran commun : image du PC en direct, écran allumé ou éteint.
Widget _screenContent({required bool on, Widget? live, String? label}) {
  if (live != null) return live;
  return DecoratedBox(
    decoration: BoxDecoration(
      gradient: on
          ? const RadialGradient(
              center: Alignment(-0.3, -0.6),
              radius: 1.3,
              colors: [Color(0xFF3A3A40), Color(0xFF1A1A1E), Color(0xFF0C0C0E)],
            )
          : const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1C1C1F), Color(0xFF060607), Color(0xFF0E0E10)],
              stops: [0, 0.55, 1],
            ),
    ),
    child: label == null
        ? null
        : Center(
            child: Text(
              label,
              style: TextStyle(
                color: on ? const Color(0x99FFFFFF) : const Color(0x33FFFFFF),
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ),
  );
}

/// Téléviseur dessiné en haut de la page TV (avec l'image du PC quand la TV
/// affiche le PC fixe).
class TvScreen extends StatelessWidget {
  final Device tv;
  final bool on;
  const TvScreen({super.key, required this.tv, required this.on});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final pc = s.device(tv.pcId);
    Widget? live;
    if (pc != null && s.hasAgent(pc) && s.tvShowsPc(tv) == true) {
      live = LiveScreen(
        uri: s
            .agent(pc)
            .streamUri(tv.pcDisplayId, width: 480, fps: 6, quality: 55),
        placeholder: const Center(child: CupertinoActivityIndicator()),
      );
    }
    return LayoutBuilder(
      builder: (ctx, c) {
        final w = c.maxWidth.clamp(0.0, 320.0) - 16;
        final h = w * 9 / 16;
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: w,
                height: h,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFF050506),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: const Color(0x33FFFFFF),
                    width: 1.2,
                  ),
                  boxShadow: [
                    if (on || live != null)
                      const BoxShadow(
                        color: Color(0x22FFFFFF),
                        blurRadius: 30,
                        spreadRadius: -6,
                      ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: _screenContent(
                    on: on || live != null,
                    live: live,
                    label: tv.model.isEmpty ? 'TV' : tv.model,
                  ),
                ),
              ),
              // Pied
              Container(width: 6, height: 12, color: const Color(0xFF2C2C30)),
              Container(
                width: w * 0.32,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF3A3A3E),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// MacBook dessiné (écran avec encoche + base) pour la page du MacBook.
class LaptopScreen extends StatelessWidget {
  final bool on;
  final String label;
  const LaptopScreen({super.key, required this.on, this.label = 'MacBook'});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, c) {
        final w = c.maxWidth.clamp(0.0, 300.0) - 40;
        final h = w * 10 / 16;
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: w,
                height: h,
                padding: const EdgeInsets.fromLTRB(5, 5, 5, 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF050506),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(11),
                    bottom: Radius.circular(3),
                  ),
                  border: Border.all(
                    color: const Color(0x40FFFFFF),
                    width: 1.2,
                  ),
                  boxShadow: [
                    if (on)
                      const BoxShadow(
                        color: Color(0x22FFFFFF),
                        blurRadius: 30,
                        spreadRadius: -6,
                      ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _screenContent(on: on, label: label),
                      // Encoche
                      Align(
                        alignment: Alignment.topCenter,
                        child: Container(
                          width: w * 0.13,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF050506),
                            borderRadius: BorderRadius.vertical(
                              bottom: Radius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Base
              Container(
                width: w + 34,
                height: 9,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF8E8E93), Color(0xFF3A3A3E)],
                  ),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(2),
                    bottom: Radius.circular(8),
                  ),
                ),
                alignment: Alignment.topCenter,
                child: Container(
                  width: w * 0.18,
                  height: 3,
                  decoration: const BoxDecoration(
                    color: Color(0xFF48484C),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(3),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
