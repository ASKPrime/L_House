import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';

/// Animation de lancement « Cinéma » (3,6 s) : le toit puis le L se dessinent
/// en gris, puis s'éclairent en blanc avec un halo qui retombe et un léger zoom.
/// Dessin vectoriel natif, calculé à chaque image (60, 90 ou 120 Hz selon l'écran).
class SplashAnimation extends StatefulWidget {
  final VoidCallback onDone;
  const SplashAnimation({super.key, required this.onDone});

  @override
  State<SplashAnimation> createState() => _SplashAnimationState();
}

class _SplashAnimationState extends State<SplashAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 3600),
        )
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) widget.onDone();
        })
        ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onDone, // un toucher passe l'animation
      child: Stack(
        children: [
          const Positioned.fill(child: LogoBackground()),
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) =>
                    CustomPaint(painter: LogoPainter(_c.value * 3.6)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dégradé graphite de l'icône L House.
class LogoBackground extends StatelessWidget {
  const LogoBackground({super.key});
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF2C2C30), Color(0xFF141416), Color(0xFF050505)],
        stops: [0, 0.55, 1],
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 0.9,
          colors: [Color(0x12FFFFFF), Color(0x00FFFFFF)],
        ),
      ),
      child: SizedBox.expand(),
    ),
  );
}

double _ease(double x) =>
    x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;
double _seg(double t, double a, double b) =>
    _ease(((t - a) / (b - a)).clamp(0.0, 1.0));

class LogoPainter extends CustomPainter {
  final double t; // secondes
  LogoPainter(this.t);

  static final Path roof = Path()
    ..moveTo(282, 440)
    ..lineTo(452, 270)
    ..quadraticBezierTo(512, 210, 572, 270)
    ..lineTo(742, 440);
  static final Path ell = Path()
    ..moveTo(282, 566)
    ..lineTo(282, 680)
    ..quadraticBezierTo(282, 820, 422, 820)
    ..lineTo(662, 820);

  static Path _partial(Path p, double k) {
    if (k <= 0) return Path();
    final out = Path();
    for (final m in p.computeMetrics()) {
      out.addPath(m.extractPath(0, m.length * k), Offset.zero);
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pr = _seg(t, .35, 1.35),
        pl = _seg(t, 1.1, 2.0),
        li = _seg(t, 2.05, 2.55);
    var gl = li;
    if (t > 2.55) {
      gl = 1 - 0.75 * _ease(((t - 2.55) / (3.0 - 2.55)).clamp(0.0, 1.0));
    }
    final zoom = 0.94 + 0.06 * _ease((t / 2.55).clamp(0.0, 1.0));

    final side = math.min(size.width, size.height) * 0.62;
    final k = side / 1024;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(k);
    canvas.translate(512, 512);
    canvas.scale(zoom);
    canvas.translate(-512, -512 - 18);

    final paths = [_partial(roof, pr), _partial(ell, pl)];
    if (gl > 0.001) {
      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 80
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Color.fromRGBO(255, 255, 255, 0.85 * gl)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 38);
      for (final p in paths) {
        canvas.drawPath(p, glow);
      }
    }
    final g = (105 + (255 - 105) * li).round(),
        b = (110 + (255 - 110) * li).round();
    final main = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 80
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Color.fromARGB(255, g, g, b)
      ..isAntiAlias = true
      ..filterQuality = ui.FilterQuality.high;
    for (final p in paths) {
      canvas.drawPath(p, main);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LogoPainter old) => old.t != t;
}
