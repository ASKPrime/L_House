import 'theme.dart';

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/govee.dart';
import '../store.dart';
import 'common.dart';
import 'profile_page.dart';
import 'device_edit_page.dart';

class LightPage extends StatefulWidget {
  final String deviceId;
  const LightPage({super.key, required this.deviceId});

  @override
  State<LightPage> createState() => _LightPageState();
}

class _LightPageState extends State<LightPage> {
  double? _dragBrightness;
  double _hue = 0;
  Timer? _debounce;

  static const presets = <(int, int, int)>[
    (255, 59, 48),
    (255, 149, 0),
    (255, 204, 0),
    (52, 199, 89),
    (0, 199, 190),
    (0, 122, 255),
    (88, 86, 214),
    (175, 82, 222),
    (255, 45, 85),
    (255, 255, 255),
  ];
  static const whites = <(String, int)>[
    ('Chaud', 2700),
    ('Neutre', 4500),
    ('Froid', 6500),
  ];

  void _send(void Function() f) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 120), f);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final d = s.device(widget.deviceId);
    if (d == null) return const AppScaffold(child: SizedBox());
    final l = s.lightState(d);
    final online = s.status[d.id] == OnlineStatus.online;
    final color = lightColor(l);
    final brightness = _dragBrightness ?? l.brightness.toDouble();

    return AppScaffold(
      navigationBar: CupertinoNavigationBar(
        leading: ModalRoute.of(context)?.canPop == true
            ? null
            : const ProfileButton(),
        middle: Text(d.name),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => openEditor(context, d),
          child: const Text('Modifier'),
        ),
      ),
      child: SafeArea(
        child: !online
            ? _Offline(device: d)
            : ListView(
                padding: const EdgeInsets.symmetric(vertical: 24),
                children: [
                  Center(
                    child: _BrightnessPill(
                      value: l.on ? brightness : 0,
                      color: color,
                      onChanged: (v) {
                        setState(() => _dragBrightness = v);
                        _send(
                          () => s.setLight(
                            d,
                            brightness: v.round().clamp(1, 100),
                          ),
                        );
                      },
                      onEnd: () => setState(() => _dragBrightness = null),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Text(
                      l.on ? '${brightness.round()} %' : 'Éteinte',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.label.resolveFrom(context),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: CupertinoButton(
                      onPressed: () {
                        haptic();
                        guard(context, () => s.setLight(d, on: !l.on));
                      },
                      child: Icon(
                        CupertinoIcons.power,
                        size: 34,
                        color: l.on
                            ? CupertinoColors.systemYellow
                            : CupertinoColors.systemGrey,
                      ),
                    ),
                  ),
                  CupertinoListSection.insetGrouped(
                    backgroundColor: const Color(0x00000000),
                    header: const Text('COULEURS'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final p in presets)
                              _Swatch(
                                color: Color.fromARGB(255, p.$1, p.$2, p.$3),
                                selected:
                                    l.kelvin == 0 &&
                                    l.r == p.$1 &&
                                    l.g == p.$2 &&
                                    l.b == p.$3,
                                onTap: () {
                                  haptic();
                                  guard(context, () => s.setLight(d, rgb: p));
                                },
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: _HueBar(
                          hue: _hue,
                          onChanged: (h) {
                            setState(() => _hue = h);
                            final c = HSVColor.fromAHSV(1, h, 1, 1).toColor();
                            _send(
                              () => s.setLight(
                                d,
                                rgb: (
                                  (c.r * 255).round(),
                                  (c.g * 255).round(),
                                  (c.b * 255).round(),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    backgroundColor: const Color(0x00000000),
                    header: const Text('BLANCS'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            for (final w in whites)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: CupertinoButton(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    color: lightColor(
                                      GoveeState(
                                        on: true,
                                        brightness: 100,
                                        kelvin: w.$2,
                                      ),
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    onPressed: () => guard(
                                      context,
                                      () => s.setLight(d, kelvin: w.$2),
                                    ),
                                    child: Text(
                                      w.$1,
                                      style: const TextStyle(
                                        color: CupertinoColors.black,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _BrightnessPill extends StatelessWidget {
  final double value; // 0..100
  final Color color;
  final ValueChanged<double> onChanged;
  final VoidCallback onEnd;
  const _BrightnessPill({
    required this.value,
    required this.color,
    required this.onChanged,
    required this.onEnd,
  });

  static const h = 300.0, w = 110.0;

  void _update(double dy) => onChanged(((1 - dy / h) * 100).clamp(1, 100));

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGrey4.resolveFrom(context);
    return GestureDetector(
      onVerticalDragUpdate: (e) => _update(e.localPosition.dy),
      onVerticalDragEnd: (_) => onEnd(),
      onTapUp: (e) {
        _update(e.localPosition.dy);
        onEnd();
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(34),
        child: Container(
          width: w,
          height: h,
          color: bg,
          alignment: Alignment.bottomCenter,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 80),
            height: h * value / 100,
            width: w,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  color,
                  Color.lerp(color, CupertinoColors.white, 0.35)!,
                ],
              ),
            ),
            alignment: Alignment.topCenter,
            child: const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Icon(
                CupertinoIcons.sun_max_fill,
                color: Color(0x99000000),
                size: 22,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? CupertinoColors.activeBlue
                : CupertinoColors.systemGrey4.resolveFrom(context),
            width: selected ? 3 : 1,
          ),
        ),
      ),
    );
  }
}

class _HueBar extends StatelessWidget {
  final double hue;
  final ValueChanged<double> onChanged;
  const _HueBar({required this.hue, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, c) {
        void upd(double x) => onChanged((x / c.maxWidth * 360).clamp(0, 359.9));
        return GestureDetector(
          onHorizontalDragUpdate: (e) => upd(e.localPosition.dx),
          onTapDown: (e) => upd(e.localPosition.dx),
          child: SizedBox(
            height: 34,
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    gradient: LinearGradient(
                      colors: [
                        for (var i = 0; i <= 6; i++)
                          HSVColor.fromAHSV(1, i * 60.0 % 360, 1, 1).toColor(),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: (hue / 360 * c.maxWidth - 15).clamp(0, c.maxWidth - 30),
                  top: 2,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
                      border: Border.all(
                        color: CupertinoColors.white,
                        width: 3,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Color(0x33000000), blurRadius: 4),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Offline extends StatelessWidget {
  final Device device;
  const _Offline({required this.device});
  @override
  Widget build(BuildContext context) {
    final s = context.read<HomeStore>();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.lightbulb_slash,
              size: 56,
              color: CupertinoColors.systemGrey,
            ),
            const SizedBox(height: 16),
            Text(
              device.ip.isEmpty
                  ? 'Adresse IP à renseigner'
                  : 'Les LED ne répondent pas',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Vérifie qu\'elles sont branchées, et que « LAN Control » est activé pour cet appareil dans l\'app Govee Home (réglages de l\'appareil).',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
            const SizedBox(height: 16),
            CupertinoButton.tinted(
              onPressed: () => s.refresh(device),
              child: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}
