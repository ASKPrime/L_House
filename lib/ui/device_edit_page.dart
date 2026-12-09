import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/wol.dart';
import '../store.dart';
import 'common.dart';

void openEditor(BuildContext context, Device d) {
  Navigator.of(context)
      .push(CupertinoPageRoute(builder: (_) => DeviceEditPage(deviceId: d.id)));
}

class DeviceEditPage extends StatefulWidget {
  final String deviceId;
  const DeviceEditPage({super.key, required this.deviceId});
  @override
  State<DeviceEditPage> createState() => _DeviceEditPageState();
}

class _DeviceEditPageState extends State<DeviceEditPage> {
  late final Device d;
  late final TextEditingController name, ip, mac, model;
  late String roomId;
  late bool favorite;

  @override
  void initState() {
    super.initState();
    d = context.read<HomeStore>().device(widget.deviceId)!;
    name = TextEditingController(text: d.name);
    ip = TextEditingController(text: d.ip);
    mac = TextEditingController(text: d.mac);
    model = TextEditingController(text: d.model);
    roomId = d.roomId;
    favorite = d.favorite;
  }

  Future<void> _save() async {
    final s = context.read<HomeStore>();
    final ipText = ip.text.trim();
    if (ipText.isNotEmpty &&
        !RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(ipText)) {
      return showMessage(
        context,
        'Adresse IP invalide',
        'Exemple : 192.168.1.170',
      );
    }
    if (mac.text.trim().isNotEmpty && parseMac(mac.text) == null) {
      return showMessage(
        context,
        'Adresse MAC invalide',
        'Exemple : 04:42:1A:12:34:56',
      );
    }
    final ipChanged = ipText != d.ip;
    d
      ..name = name.text.trim().isEmpty ? d.name : name.text.trim()
      ..ip = ipText
      ..mac = mac.text.trim().toUpperCase()
      ..model = model.text.trim()
      ..roomId = roomId
      ..favorite = favorite;
    if (ipChanged) d.paired = false;
    await s.save();
    s.refresh(d);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text('Supprimer « ${d.name} » ?'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<HomeStore>().removeDevice(d);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  void _pickRoom() {
    final s = context.read<HomeStore>();
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Pièce'),
        actions: [
          for (final r in s.rooms)
            CupertinoActionSheetAction(
              onPressed: () {
                setState(() => roomId = r.id);
                Navigator.pop(ctx);
              },
              child: Text(r.name),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Annuler'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        middle: Text(d.kind.label),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _save,
          child: const Text(
            'OK',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      child: SafeArea(
        child: ListView(
          children: [
            CupertinoFormSection.insetGrouped(
              header: const Text('APPAREIL'),
              children: [
                CupertinoTextFormFieldRow(
                  controller: name,
                  prefix: const Text('Nom'),
                  textAlign: TextAlign.end,
                ),
                CupertinoTextFormFieldRow(
                  controller: model,
                  prefix: const Text('Modèle'),
                  textAlign: TextAlign.end,
                  placeholder: 'Facultatif',
                ),
                CupertinoListTile(
                  title: const Text('Pièce'),
                  additionalInfo: Text(s.room(roomId)?.name ?? '—'),
                  trailing: const CupertinoListTileChevron(),
                  onTap: _pickRoom,
                ),
                CupertinoListTile(
                  title: const Text('Favori'),
                  trailing: CupertinoSwitch(
                    value: favorite,
                    onChanged: (v) => setState(() => favorite = v),
                  ),
                ),
              ],
            ),
            CupertinoFormSection.insetGrouped(
              header: const Text('RÉSEAU'),
              footer: Text(switch (d.kind) {
                DeviceKind.computer => 'L\'adresse MAC sert à allumer l\'ordinateur à distance. Windows : ipconfig /all (« Adresse physique » de la carte Ethernet).',
                DeviceKind.tv =>
                  'Changer l\'IP demandera d\'associer la TV à nouveau.',
                DeviceKind.light => 'Visible dans l\'app Govee Home ou sur la page de ta Bbox (appareils connectés).',
              }),
              children: [
                CupertinoTextFormFieldRow(
                  controller: ip,
                  prefix: const Text('Adresse IP'),
                  textAlign: TextAlign.end,
                  placeholder: '192.168.1.x',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                if (d.kind == DeviceKind.computer)
                  CupertinoTextFormFieldRow(
                    controller: mac,
                    prefix: const Text('Adresse MAC'),
                    textAlign: TextAlign.end,
                    placeholder: 'AA:BB:CC:DD:EE:FF',
                  ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              children: [
                CupertinoListTile(
                  title: const Center(
                    child: Text(
                      'Supprimer l\'appareil',
                      style: TextStyle(color: CupertinoColors.systemRed),
                    ),
                  ),
                  onTap: _delete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
