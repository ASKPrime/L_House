// Sur Mac, l'app L House fait aussi office d'agent tant qu'elle est ouverte :
// les autres appareils voient l'écran du Mac, changent le son, le mettent en veille.
import 'dart:io';

import 'package:maison_agent/capture_mac.dart' as perms;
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
  _removeLoginItem();
  // Fenêtres de macOS pour « Enregistrement de l'écran » et « Accessibilité »
  // (à refaire après une mise à jour : l'app n'est pas signée par Apple).
  perms.macRequestPermissions();
}

/// L'agent séparé des versions précédentes n'est plus utile.
Future<void> _removeOldAgent() async {
  final f = File('$_launchAgents/$_oldAgentLabel.plist');
  if (!f.existsSync()) return;
  try {
    final uid = (await Process.run('/usr/bin/id', [
      '-u',
    ])).stdout.toString().trim();
    await Process.run('/bin/launchctl', [
      'bootout',
      'gui/$uid/$_oldAgentLabel',
    ]);
    f.deleteSync();
  } catch (_) {}
}

/// L'agent s'arrête avec l'app : plus de lancement à l'ouverture de session.
void _removeLoginItem() {
  try {
    final f = File('$_launchAgents/$_appLabel.plist');
    if (f.existsSync()) f.deleteSync();
  } catch (_) {}
}

/// Ouvre les réglages de confidentialité (Enregistrement de l'écran,
/// Accessibilité) pour autoriser L House.
Future<void> openMacPrivacy(String pane) => Process.run('/usr/bin/open', [
  'x-apple.systempreferences:com.apple.preference.security?$pane',
]);

bool macCanControl() => Platform.isMacOS && perms.macCanControl();
bool macCanCapture() => Platform.isMacOS && perms.macCanCapture();
