import 'dart:io';
import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/agent_client.dart';
import '../store.dart';
import 'common.dart';
import 'live_screen.dart';

/// Bureau à distance : image en direct d'un écran du PC, souris et clavier.
class RemoteDesktopPage extends StatefulWidget {
  final String pcId;
  final String? displayId;
  const RemoteDesktopPage({super.key, required this.pcId, this.displayId});

  @override
  State<RemoteDesktopPage> createState() => _RemoteDesktopPageState();
}

class _RemoteDesktopPageState extends State<RemoteDesktopPage> {
  String? displayId;
  bool keyboard = false;
  final _keys = FocusNode();
  final _text = TextEditingController(text: _sentinel);
  DateTime _lastMove = DateTime(0);
  Timer? _longPress;
  bool _rightClicked = false;
  String _downBtn = 'left';
  bool _touchPending = false;
  // Alt (Windows) / Option (Mac) seul : prendre ou rendre la main.
  bool control = true;
  bool _altAlone = false;
  double _panAcc = 0;

  // Un caractère toujours présent : son effacement = touche Retour arrière.
  static const _sentinel = '​';

  HomeStore get s => context.read<HomeStore>();
  Device get pc => s.device(widget.pcId)!;

  @override
  void initState() {
    super.initState();
    displayId = widget.displayId;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // Mac : sans « Accessibilité », la souris et le clavier sont ignorés.
    s
        .agent(pc)
        .status()
        .then((st) {
          if (!mounted || st['canControl'] != false) return;
          showMessage(
            context,
            'Contrôle non autorisé sur le Mac',
            'Sur le Mac : L House › Réglages › Ce Mac › Autoriser le contrôle, puis active L House. À refaire après chaque mise à jour.',
          );
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _keys.dispose();
    _text.dispose();
    _longPress?.cancel();
    super.dispose();
  }

  void _send(Map<String, dynamic> e) {
    if (!control) return;
    s.agent(pc).input({'display': displayId, ...e});
  }

  Offset _norm(Offset local, Size size) =>
      Offset(local.dx / size.width, local.dy / size.height);

  void _onText(String v) {
    if (!v.startsWith(_sentinel)) {
      _send({'type': 'key', 'vk': 0x08}); // retour arrière
    } else if (v.length > 1) {
      _send({'type': 'text', 'text': v.substring(1)});
    }
    _text.value = const TextEditingValue(
      text: _sentinel,
      selection: TextSelection.collapsed(offset: 1),
    );
  }

  static final _modifierKeys = {
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.fn,
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    final alt =
        k == LogicalKeyboardKey.altLeft || k == LogicalKeyboardKey.altRight;
    if (alt) {
      if (e is KeyDownEvent) _altAlone = true;
      if (e is KeyUpEvent && _altAlone) {
        _altAlone = false;
        setState(() => control = !control);
        HapticFeedback.selectionClick();
      }
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent) _altAlone = false;
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.handled;
    }
    if (!control || _modifierKeys.contains(k)) return KeyEventResult.handled;
    final hw = HardwareKeyboard.instance;
    final toWindows = !pc.model.toLowerCase().contains('mac');
    final vk = _vk[k];
    final mods = <int>[
      if (hw.isControlPressed) 0x11,
      if (hw.isAltPressed) 0x12,
      // ⌘ du Mac = Ctrl sur le PC (⌘C copie, ⌘V colle…).
      if (hw.isMetaPressed) toWindows && Platform.isMacOS ? 0x11 : 0x5B,
    ];
    if (vk != null || mods.isNotEmpty) {
      final label = k.keyLabel;
      final code =
          vk ?? (label.length == 1 ? label.toUpperCase().codeUnitAt(0) : null);
      if (code == null) return KeyEventResult.handled;
      _send({
        'type': 'key',
        'vk': code,
        'mods': [if (hw.isShiftPressed) 0x10, ...mods.toSet()],
      });
    } else if (e.character != null && e.character!.isNotEmpty) {
      _send({'type': 'text', 'text': e.character});
    }
    return KeyEventResult.handled;
  }

  static final _vk = <LogicalKeyboardKey, int>{
    LogicalKeyboardKey.enter: 0x0D,
    LogicalKeyboardKey.backspace: 0x08,
    LogicalKeyboardKey.tab: 0x09,
    LogicalKeyboardKey.escape: 0x1B,
    LogicalKeyboardKey.delete: 0x2E,
    LogicalKeyboardKey.arrowLeft: 0x25,
    LogicalKeyboardKey.arrowUp: 0x26,
    LogicalKeyboardKey.arrowRight: 0x27,
    LogicalKeyboardKey.arrowDown: 0x28,
    LogicalKeyboardKey.home: 0x24,
    LogicalKeyboardKey.end: 0x23,
    LogicalKeyboardKey.pageUp: 0x21,
    LogicalKeyboardKey.pageDown: 0x22,
    LogicalKeyboardKey.f5: 0x74,
  };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<HomeStore>();
    final displays = (store.displays[widget.pcId] ?? const <PcDisplay>[])
        .where((d) => d.active)
        .toList();
    displayId ??=
        (displays.where((d) => d.primary).firstOrNull ?? displays.firstOrNull)
            ?.id;
    final disp = displays.where((d) => d.id == displayId).firstOrNull;
    final aspect = disp?.width != null ? disp!.width! / disp.height! : 16 / 9;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final width = (MediaQuery.sizeOf(context).longestSide * dpr)
        .clamp(640, 1280)
        .round();

    final isDesktop =
        Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFF000000),
      child: Focus(
        focusNode: _keys,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: aspect,
                child: LayoutBuilder(
                  builder: (ctx, c) {
                    final size = c.biggest;
                    return Listener(
                      onPointerHover: (e) {
                        final now = DateTime.now();
                        if (now.difference(_lastMove).inMilliseconds < 33) {
                          return;
                        }
                        _lastMove = now;
                        final p = _norm(e.localPosition, size);
                        _send({'type': 'move', 'x': p.dx, 'y': p.dy});
                      },
                      onPointerDown: (e) {
                        _keys.requestFocus();
                        final p = _norm(e.localPosition, size);
                        _downBtn = e.buttons == kSecondaryMouseButton
                            ? 'right'
                            : 'left';
                        _rightClicked = false;
                        if (e.kind == PointerDeviceKind.touch) {
                          // Doigt : clic au relâchement, glisser = cliquer-glisser, appui long = clic droit.
                          _touchPending = true;
                          _send({'type': 'move', 'x': p.dx, 'y': p.dy});
                          _longPress = Timer(
                            const Duration(milliseconds: 550),
                            () {
                              _touchPending = false;
                              _rightClicked = true;
                              HapticFeedback.mediumImpact();
                              _send({'type': 'click', 'button': 'right'});
                            },
                          );
                        } else {
                          _send({
                            'type': 'down',
                            'button': _downBtn,
                            'x': p.dx,
                            'y': p.dy,
                          });
                        }
                      },
                      onPointerMove: (e) {
                        final p = _norm(e.localPosition, size);
                        if (_touchPending) {
                          _longPress?.cancel();
                          _touchPending = false;
                          _send({'type': 'down', 'button': 'left'});
                        }
                        final now = DateTime.now();
                        if (now.difference(_lastMove).inMilliseconds < 33) {
                          return;
                        }
                        _lastMove = now;
                        _send({'type': 'move', 'x': p.dx, 'y': p.dy});
                      },
                      onPointerUp: (e) {
                        _longPress?.cancel();
                        final p = _norm(e.localPosition, size);
                        if (_rightClicked) return;
                        if (_touchPending) {
                          _touchPending = false;
                          _send({
                            'type': 'click',
                            'button': 'left',
                            'x': p.dx,
                            'y': p.dy,
                          });
                          return;
                        }
                        _send({
                          'type': 'up',
                          'button': _downBtn,
                          'x': p.dx,
                          'y': p.dy,
                        });
                      },
                      // Trackpad du Mac : défilement à deux doigts.
                      onPointerPanZoomStart: (_) => _panAcc = 0,
                      onPointerPanZoomUpdate: (e) {
                        _panAcc += e.panDelta.dy;
                        final notches = _panAcc / 40;
                        if (notches.abs() >= 0.25) {
                          _send({'type': 'scroll', 'delta': notches});
                          _panAcc = 0;
                        }
                      },
                      onPointerSignal: (e) {
                        if (e is PointerScrollEvent) {
                          _send({
                            'type': 'scroll',
                            'delta': -e.scrollDelta.dy / 100,
                          });
                        }
                      },
                      child: LiveScreen(
                        uri: disp == null
                            ? null
                            : store
                                  .agent(pc)
                                  .streamUri(
                                    disp.id,
                                    width: width,
                                    fps: 30,
                                    quality: 55,
                                  ),
                        fit: BoxFit.contain,
                        placeholder: const Center(
                          child: CupertinoActivityIndicator(
                            color: CupertinoColors.white,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            // Champ invisible pour le clavier du téléphone
            if (keyboard)
              Positioned(
                left: 0,
                bottom: 0,
                width: 1,
                height: 1,
                child: Opacity(
                  opacity: 0,
                  child: CupertinoTextField(
                    controller: _text,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: _onText,
                    onSubmitted: (_) {
                      _send({'type': 'key', 'vk': 0x0D});
                      setState(() => keyboard = true);
                    },
                  ),
                ),
              ),
            if (isDesktop)
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _Toolbar(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            control
                                ? '${Platform.isMacOS ? 'Option' : 'Alt'} pour rendre la main'
                                : '${Platform.isMacOS ? 'Option' : 'Alt'} pour prendre la main',
                            style: const TextStyle(
                              color: Color(0xFFEBEBF5),
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _Toolbar(
                    children: [
                      _ToolButton(
                        CupertinoIcons.xmark,
                        () => Navigator.pop(context),
                      ),
                      for (final d in displays)
                        _ToolButton(
                          d.portrait
                              ? CupertinoIcons.device_phone_portrait
                              : CupertinoIcons.desktopcomputer,
                          () => setState(() => displayId = d.id),
                          selected: d.id == displayId,
                        ),
                      _ToolButton(
                        CupertinoIcons.keyboard,
                        () => setState(() => keyboard = !keyboard),
                        selected: keyboard,
                      ),
                      _ToolButton(
                        CupertinoIcons.chevron_up,
                        () => _send({'type': 'scroll', 'delta': 3}),
                      ),
                      _ToolButton(
                        CupertinoIcons.chevron_down,
                        () => _send({'type': 'scroll', 'delta': -3}),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  final List<Widget> children;
  const _Toolbar({required this.children});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xB3202024),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: children),
  );
}

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;
  const _ToolButton(this.icon, this.onTap, {this.selected = false});
  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.all(8),
    minimumSize: const Size(36, 36),
    onPressed: onTap,
    child: Icon(
      icon,
      size: 20,
      color: selected ? CupertinoColors.white : const Color(0xFF8E8E93),
    ),
  );
}
