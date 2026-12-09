import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import 'live_screen.dart';

/// Écran seul, dans le même style que les écrans du PC fixe : rectangle
/// sombre arrondi, liseré clair, libellé au centre ou image en direct.
class _PlainScreen extends StatelessWidget {
  final double aspect; // largeur / hauteur
  final String label;
  final bool on;
  final Widget? live;
  const _PlainScreen({
    required this.aspect,
    required this.label,
    required this.on,
    this.live,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, c) {
        // Même taille qu'un écran 27" sur la page du PC fixe.
        final maxW = (c.maxWidth - 40).clamp(0.0, 300.0);
        const maxH = 190.0;
        var w = maxW, h = maxW / aspect;
        if (h > maxH) {
          h = maxH;
          w = h * aspect;
        }
        return Center(
          child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xFF0B0B0D),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: on ? const Color(0x55FFFFFF) : const Color(0x33FFFFFF),
                width: 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child:
                live ??
                Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: on
                          ? const Color(0x99FFFFFF)
                          : const Color(0x55FFFFFF),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
          ),
        );
      },
    );
  }
}

/// Écran de la TV (image du PC en direct quand la TV affiche le PC fixe).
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
            .streamUri(tv.pcDisplayId, width: 480, fps: 10, quality: 55),
        placeholder: const Center(child: CupertinoActivityIndicator()),
      );
    }
    return _PlainScreen(
      aspect: 16 / 9,
      label: _inches(tv.model) ?? 'TV',
      on: on || live != null,
      live: live,
    );
  }
}

/// Écran du MacBook.
class LaptopScreen extends StatelessWidget {
  final bool on;
  final String label;
  const LaptopScreen({super.key, required this.on, this.label = 'MacBook'});

  @override
  Widget build(BuildContext context) =>
      _PlainScreen(aspect: 16 / 10, label: label, on: on);
}

/// « TCL 55" P8K » → « 55" », comme les écrans du PC.
String? _inches(String model) =>
    RegExp(r'(\d{2,3})\s*(?:"|pouces|”)').firstMatch(model)?.group(1) == null
    ? null
    : '${RegExp(r'(\d{2,3})\s*(?:"|pouces|”)').firstMatch(model)!.group(1)}"';
