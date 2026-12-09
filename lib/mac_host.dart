// Sur Mac, l'app L House fait aussi office d'agent : les autres appareils
// voient l'écran du Mac, le contrôlent, changent le son, le mettent en veille.
import 'dart:io';

import 'package:maison_agent/server.dart' as agent;

const _appLabel = 'fr.alexis.lhouse.app';
const _oldAgentLabel = 'fr.alexis.lhouse.agent';

String get _launchAgents =>
    '${Platform.environment['HOME']}/Library/LaunchAgents';

Future<void> startMacHost() async {
  if (!Platform.isMacOS) return;
  await _removeOldAgent();
  try {
    await agent.startAgent();
  } catch (_) {
    // Port déjà pris (ancienne version de l'agent encore active) : ignoré.
  }
  _ensureLoginItem();
}

/// L'agent séparé des versions précédentes n'est plus utile.
Future<void> _removeOldAgent() async {
  final f = File('$_launchAgents/$_oldAgentLabel.plist');
  if (!f.existsSync()) return;
  try {
    final uid = (await Process.run('/usr/bin/id', ['-u'])).stdout.toString().trim();
    await Process.run('/bin/launchctl', ['bootout', 'gui/$uid/$_oldAgentLabel']);
    f.deleteSync();
  } catch (_) {}
}

/// Ouvre L House (en arrière-plan) à chaque ouverture de session, pour que
/// le Mac reste pilotable.
void _ensureLoginItem() {
  final exe = Platform.resolvedExecutable;
  final i = exe.indexOf('.app/');
  if (i < 0) return;
  final app = exe.substring(0, i + 4);
  if (!app.startsWith('/Applications/')) return; // pas pour les essais
  final f = File('$_launchAgents/$_appLabel.plist');
  final plist = '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$_appLabel</string>
  <key>ProgramArguments</key>
  <array><string>/usr/bin/open</string><string>-g</string><string>-j</string><string>-a</string><string>$app</string></array>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
''';
  try {
    if (f.existsSync() && f.readAsStringSync() == plist) return;
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(plist);
  } catch (_) {}
}

/// Ouvre les réglages de confidentialité (Enregistrement de l'écran,
/// Accessibilité) pour autoriser L House.
Future<void> openMacPrivacy(String pane) => Process.run('/usr/bin/open', [
  'x-apple.systempreferences:com.apple.preference.security?$pane',
]);
