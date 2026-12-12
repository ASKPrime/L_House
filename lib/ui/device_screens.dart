import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';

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

/// Logo affiché sur l'écran de la TV pendant une app de streaming (l'image
/// de ces apps est protégée : une capture serait noire).
const _streamingLogos = {
  'com.netflix': 'netflix',
  'youtube': 'youtube',
  'spotify': 'spotify',
  'amazonvideo': 'prime',
  'disney': 'disney',
};

String? _logoFor(String? app) {
  if (app == null) return null;
  for (final e in _streamingLogos.entries) {
    if (app.contains(e.key)) return 'assets/apps/${e.value}.png';
  }
  return null;
}

/// Écran de la TV : image du PC quand elle l'affiche, logo de l'app de
/// streaming en cours, sinon l'image de la TV elle-même (mode développeur).
class TvScreen extends StatelessWidget {
  final Device tv;
  final bool on;
  const TvScreen({super.key, required this.tv, required this.on});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final pc = s.device(tv.pcId);
    final st = s.tvState(tv);
    Widget? live;
    // Pas de flux du PC ici : il ne tourne que pendant la prise en main.
    if (pc != null && s.hasAgent(pc) && s.tvShowsPc(tv) == true) {
      live = const ColoredBox(
        color: Color(0xFF000000),
        child: Center(
          child: Icon(
            CupertinoIcons.desktopcomputer,
            color: Color(0x88FFFFFF),
            size: 48,
          ),
        ),
      );
    } else if (st.isOn == true && _logoFor(st.app) != null) {
      live = ColoredBox(
        color: const Color(0xFF000000),
        child: Center(
          child: Image.asset(_logoFor(st.app)!, width: 64, height: 64),
        ),
      );
    } else if (st.isOn == true) {
      live = _TvImage(tv: tv);
    }
    return _PlainScreen(
      aspect: 16 / 9,
      label: _inches(tv.model) ?? 'TV',
      on: on || live != null,
      live: live,
    );
  }
}

/// Image de la TV par ADB, en pause quand elle n'est pas visible.
class _TvImage extends StatefulWidget {
  final Device tv;
  const _TvImage({required this.tv});

  @override
  State<_TvImage> createState() => _TvImageState();
}

class _TvImageState extends State<_TvImage> with WidgetsBindingObserver {
  Stream<Uint8List>? _frames;
  Uint8List? _last;
  bool _visible = true;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Application en arrière-plan (jeu au premier plan) : plus d'image de la TV.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    setState(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  void _sync() {
    final want = _visible && _foreground;
    if (want && _frames == null) {
      _frames = context.read<HomeStore>().tvFrames(widget.tv);
    } else if (!want) {
      _frames = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HomeStore>().tvImageState[widget.tv.id];
    Widget body(Uint8List? img) {
      if (img != null) {
        // Décodée en petit : la capture de la TV est en 4K.
        return Image.memory(
          img,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          cacheWidth: 480,
        );
      }
      if (state == 'approve') {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Sur la TV, choisis « Toujours autoriser » puis OK',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 12),
            ),
          ),
        );
      }
      return const SizedBox.expand();
    }

    if (_frames == null) return body(_last);
    return StreamBuilder<Uint8List>(
      stream: _frames,
      builder: (ctx, snap) {
        if (snap.data != null) _last = snap.data;
        return body(_last);
      },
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
