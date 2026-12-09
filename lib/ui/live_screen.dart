import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';

import '../net/mjpeg.dart';

/// Image en direct d'un écran du PC.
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

class _LiveScreenState extends State<LiveScreen> {
  Stream<Uint8List>? _stream;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(LiveScreen old) {
    super.didUpdateWidget(old);
    if (old.uri != widget.uri) _open();
  }

  void _open() =>
      _stream = widget.uri == null ? null : mjpegFrames(widget.uri!);

  @override
  Widget build(BuildContext context) {
    final ph = widget.placeholder ?? const SizedBox.expand();
    if (_stream == null) return ph;
    return StreamBuilder<Uint8List>(
      stream: _stream,
      builder: (ctx, snap) {
        final data = snap.data;
        if (data == null) return ph;
        return Image.memory(
          data,
          fit: widget.fit,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        );
      },
    );
  }
}
