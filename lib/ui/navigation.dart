import 'package:cupertino_ui/cupertino_ui.dart';

import '../models.dart';
import 'computer_page.dart';
import 'light_page.dart';
import 'tv_remote_page.dart';

void openDevice(BuildContext context, Device d) {
  final page = switch (d.kind) {
    DeviceKind.tv => TvRemotePage(deviceId: d.id),
    DeviceKind.light => LightPage(deviceId: d.id),
    DeviceKind.computer => ComputerPage(deviceId: d.id),
  };
  // La télécommande (fond noir) s'ouvre en plein écran, sans la barre d'onglets.
  Navigator.of(
    context,
    rootNavigator: d.kind == DeviceKind.tv,
  ).push(CupertinoPageRoute(builder: (_) => page));
}
