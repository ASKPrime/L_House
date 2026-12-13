import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../net/mjpeg.dart';

/// Image en direct d'un écran du PC. Le flux s'arrête quand l'écran n'est
/// pas visible (autre onglet, app en arrière-plan) pour ne pas charger le PC.
class LiveScreen extends StatefulWidget {
  final Uri? uri;
  final BoxFit fit;
  final Widget? placeholder;
  const LiveScreen({
    super.key,
    required this.uri,
    this.fit = BoxFit.cover,
    this.placeholder,
  });

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> with WidgetsBindingObserver {
  Stream<Uint8List>? _stream;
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg != _foreground) setState(() => _foreground = fg);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didUpdateWidget(LiveScreen old) {
    super.didUpdateWidget(old);
    if (old.uri != widget.uri) {
      _stream = null;
      _sync();
    }
  }

  void _sync() {
    final want = widget.uri != null && _visible && _foreground;
    if (want && _stream == null) {
      _stream = mjpegFrames(widget.uri!);
    } else if (!want) {
      _stream = null; // StreamBuilder se désabonne : la connexion se ferme
    }
  }

  @override
  Widget build(BuildContext context) {
    final ph = widget.placeholder ?? const SizedBox.expand();
    Widget frame(Uint8List? data) =>
        data == null ? ph : _JpegView(data: data, fit: widget.fit);
    if (_stream == null) return frame(_last);
    return StreamBuilder<Uint8List>(
      stream: _stream,
      builder: (ctx, snap) {
        if (snap.data != null) _last = snap.data;
        return frame(_last);
      },
    );
  }
}

/// Affiche une image JPEG du flux sans passer par le cache d'images de
/// Flutter : avec Image.memory, chaque image (30 par seconde) y était gardée
/// jusqu'à 100 Mo, ce qui chargeait la mémoire de l'ordinateur.
class _JpegView extends StatefulWidget {
  final Uint8List data;
  final BoxFit fit;
  const _JpegView({required this.data, required this.fit});

  @override
  State<_JpegView> createState() => _JpegViewState();
}

class _JpegViewState extends State<_JpegView> {
  ui.Image? _image;
  int _seq = 0;
  bool _decoding = false;
  Uint8List? _pending;

  @override
  void initState() {
    super.initState();
    _decode(widget.data);
  }

  @override
  void didUpdateWidget(_JpegView old) {
    super.didUpdateWidget(old);
    if (!identical(old.data, widget.data)) _decode(widget.data);
  }

  // Une seule décompression à la fois ; si des images arrivent entre-temps,
  // seule la plus récente est décodée.
  Future<void> _decode(Uint8List data) async {
    if (_decoding) {
      _pending = data;
      return;
    }
    _decoding = true;
    final seq = ++_seq;
    try {
      final codec = await ui.instantiateImageCodec(data);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted || seq != _seq) {
        frame.image.dispose();
      } else {
        final old = _image;
        setState(() => _image = frame.image);
        old?.dispose();
      }
    } catch (_) {
      // image abîmée : on garde la précédente
    } finally {
      _decoding = false;
      final next = _pending;
      _pending = null;
      if (next != null && mounted) _decode(next);
    }
  }

  @override
  void dispose() {
    _seq++;
    _image?.dispose();
    _image = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _image == null
      ? const SizedBox.expand()
      : RawImage(
          image: _image,
          fit: widget.fit,
          filterQuality: FilterQuality.medium,
        );
}
