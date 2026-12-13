// Raccourcis système pendant la prise en main (Win, Alt+Tab, Alt+F4, ⌘Tab,
// ⌘Q…) : sans ça, l'ordinateur devant soi les garde pour lui. Le code natif
// (Windows : crochet clavier ; Mac : event tap) les intercepte tant que
// L House est au premier plan et les transmet ici, pour l'ordinateur
// contrôlé.
import 'dart:io';

import 'package:flutter/services.dart';

class SystemKeys {
  static const _ch = MethodChannel('lhouse/keys');
  static bool _ready = false;

  /// Raccourci intercepté : touche Windows (VK_*) et modificateurs (VK_*).
  static void Function(int vk, List<int> mods)? onCombo;

  /// Raccourci global du PC (Ctrl+Alt+J/B/T) : « gaming », « desk » ou « tv ».
  static void Function(String mode)? onHotkey;

  static void _listen() {
    if (_ready) return;
    _ready = true;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'combo') {
        final a = call.arguments as Map;
        onCombo?.call(a['vk'] as int, [
          for (final m in (a['mods'] as List? ?? const [])) m as int,
        ]);
      } else if (call.method == 'hotkey') {
        onHotkey?.call(call.arguments as String);
      }
      return null;
    });
  }

  /// À appeler au démarrage pour recevoir les raccourcis globaux.
  static void listenHotkeys(void Function(String mode) handler) {
    if (!Platform.isWindows) return;
    onHotkey = handler;
    _listen();
  }

  /// Active ou coupe l'interception. false si indisponible (Mac sans
  /// « Accessibilité », téléphone…).
  static Future<bool> capture(bool on) async {
    if (!Platform.isWindows && !Platform.isMacOS) return false;
    _listen();
    try {
      return await _ch.invokeMethod<bool>('capture', on) ?? false;
    } catch (_) {
      return false;
    }
  }
}
