import 'dart:typed_data';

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
    Widget frame(Uint8List? data) => data == null
        ? ph
        : Image.memory(
            data,
            fit: widget.fit,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
          );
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
