// Agent L House (exécutable) : MaisonAgent.exe sous Windows.
import 'dart:io';

import 'package:maison_agent/server.dart';

Future<void> main(List<String> args) async {
  if (!Platform.isWindows && !isMac) {
    stderr.writeln('L\'agent L House fonctionne sous Windows et macOS.');
    exit(1);
  }
  if (args.contains('--install')) return isMac ? installMac() : install();
  if (args.contains('--uninstall')) return isMac ? uninstallMac() : uninstall();

  await startAgent();
  if (!isMac) exitWithApp();
  stdout.writeln('Agent L House $version prêt sur le port $port.');
  stdout.writeln('Code à saisir dans l\'application : ${await loadToken()}');
}
