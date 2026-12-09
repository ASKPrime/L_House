import 'dart:async';

import 'theme.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/agent_client.dart';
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
  late final TextEditingController name, ip, mac, model, token;
  late String roomId;
  late bool inTabs;
  late String pcId, pcDisplayId;
  late int hdmi;
  late int consoleHdmi;

  @override
  void initState() {
    super.initState();
    d = context.read<HomeStore>().device(widget.deviceId)!;
    name = TextEditingController(text: d.name);
    ip = TextEditingController(text: d.ip);
    mac = TextEditingController(text: d.mac);
    model = TextEditingController(text: d.model);
    roomId = d.roomId;
    token = TextEditingController(text: d.agentToken);
    inTabs = context.read<HomeStore>().profile?.tabs.contains(d.id) ?? false;
    pcId = d.pcId;
    pcDisplayId = d.pcDisplayId;
    hdmi = d.pcHdmiInput;
    consoleHdmi = d.consoleHdmiInput;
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
    d
      ..name = name.text.trim().isEmpty ? d.name : name.text.trim()
      ..ip = ipText
      ..mac = mac.text.trim().toUpperCase()
      ..model = model.text.trim()
      ..roomId = roomId
      ..agentToken = token.text.trim().toUpperCase()
      ..pcId = pcId
      ..pcDisplayId = pcDisplayId
      ..pcHdmiInput = hdmi
      ..consoleHdmiInput = consoleHdmi;
    final p = s.profile;
    if (p != null && inTabs != p.tabs.contains(d.id)) {
      if (inTabs && p.tabs.length >= 4) {
        return showMessage(
          context,
          'Barre du bas pleine',
          'Retire d\'abord un appareil (4 au maximum).',
        );
      }
      inTabs ? p.tabs.add(d.id) : p.tabs.remove(d.id);
    }
    await s.save();
    s.refresh(d);
    if (d.kind == DeviceKind.computer) unawaited(s.locateAgent(d));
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

  Widget _pcSection(HomeStore s) {
    final pcs = s.ofKind(DeviceKind.computer);
    final pc = s.device(pcId);
    final list = pc == null ? null : s.displays[pc.id];
    final disp = list?.where((x) => x.id == pcDisplayId).firstOrNull;
    return CupertinoFormSection.insetGrouped(
      backgroundColor: const Color(0x00000000),
      header: const Text('Branchée à un PC'),
      footer: const Text(
        'Permet d\'afficher ou non le PC sur cette TV sans débrancher le câble HDMI.',
      ),
      children: [
        CupertinoListTile(
          title: const Text('Ordinateur'),
          additionalInfo: Text(pc?.name ?? 'Aucun'),
          trailing: const CupertinoListTileChevron(),
          onTap: () => _sheet<String>(
            'Ordinateur',
            [('', 'Aucun'), for (final p in pcs) (p.id, p.name)],
            (v) {
              setState(() {
                pcId = v;
                pcDisplayId = '';
              });
              final p = s.device(v);
              if (p != null && s.hasAgent(p)) s.loadDisplays(p);
            },
          ),
        ),
        if (pc != null)
          CupertinoListTile(
            title: const Text('Écran du PC'),
            additionalInfo: Text(
              disp?.name ?? (pcDisplayId.isEmpty ? 'À choisir' : 'Enregistré'),
            ),
            trailing: const CupertinoListTileChevron(),
            onTap: () async {
              if (!s.hasAgent(pc)) {
                return showMessage(
                  context,
                  'Agent requis',
                  'Installe d\'abord l\'agent L House sur ${pc.name}.',
                );
              }
              await s.loadDisplays(pc);
              final l = s.displays[pc.id] ?? const <PcDisplay>[];
              if (!mounted) return;
              if (l.isEmpty) {
                return showMessage(
                  context,
                  'Aucun écran',
                  s.agentErrors[pc.id] ?? 'Le PC ne répond pas.',
                );
              }
              _sheet<String>('Quel écran est cette TV ?', [
                for (final x in l) (x.id, '${x.name} · ${x.connection}'),
              ], (v) => setState(() => pcDisplayId = v));
            },
          ),
        if (pc != null)
          CupertinoListTile(
            title: const Text('Entrée HDMI du PC'),
            additionalInfo: Text(hdmi == 0 ? 'Ne pas changer' : 'HDMI $hdmi'),
            trailing: const CupertinoListTileChevron(),
            onTap: () => _sheet<int>('Entrée HDMI', [
              (0, 'Ne pas changer'),
              for (var i = 1; i <= 4; i++) (i, 'HDMI $i'),
            ], (v) => setState(() => hdmi = v)),
          ),
        CupertinoListTile(
          title: const Text('Entrée HDMI de la console'),
          additionalInfo: Text(
            consoleHdmi == 0 ? 'Aucune' : 'HDMI $consoleHdmi',
          ),
          trailing: const CupertinoListTileChevron(),
          onTap: () => _sheet<int>('Entrée HDMI de la console', [
            (0, 'Aucune'),
            for (var i = 1; i <= 4; i++) (i, 'HDMI $i'),
          ], (v) => setState(() => consoleHdmi = v)),
        ),
      ],
    );
  }

  void _sheet<T>(
    String title,
    List<(T, String)> options,
    void Function(T) onPick,
  ) {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(title),
        actions: [
          for (final o in options)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                onPick(o.$1);
              },
              child: Text(o.$2),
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
    return AppScaffold(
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
              backgroundColor: const Color(0x00000000),
              header: const Text('Appareil'),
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
                if (d.kind == DeviceKind.tv && d.paired)
                  CupertinoListTile(
                    title: const Text('Associer à nouveau'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () async {
                      d.paired = false;
                      await s.save();
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                if (s.profile != null)
                  CupertinoListTile(
                    title: Text('Dans la barre de ${s.profile!.name}'),
                    trailing: CupertinoSwitch(
                      value: inTabs,
                      onChanged: (v) => setState(() => inTabs = v),
                    ),
                  ),
              ],
            ),
            CupertinoFormSection.insetGrouped(
              backgroundColor: const Color(0x00000000),
              header: const Text('Réseau'),
              footer: Text(switch (d.kind) {
                DeviceKind.computer => 'L\'adresse MAC sert à allumer l\'ordinateur à distance. Windows : ipconfig /all (« Adresse physique » de la carte Ethernet).',
                DeviceKind.tv => 'L\'adresse MAC permet d\'allumer la TV depuis la veille (TV : Paramètres › Système › À propos › État du réseau, ou page de la Bbox).',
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
            if (d.kind == DeviceKind.computer)
              CupertinoFormSection.insetGrouped(
                backgroundColor: const Color(0x00000000),
                header: const Text('Agent L House'),
                footer: const Text(
                  'Code affiché par MaisonAgent.exe sur le PC (écrans, résolution, extinction).',
                ),
                children: [
                  CupertinoTextFormFieldRow(
                    controller: token,
                    prefix: const Text('Code'),
                    textAlign: TextAlign.end,
                    placeholder: 'ABCD2345',
                    textCapitalization: TextCapitalization.characters,
                  ),
                ],
              ),
            if (d.kind == DeviceKind.tv) _pcSection(s),
            CupertinoListSection.insetGrouped(
              backgroundColor: const Color(0x00000000),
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
