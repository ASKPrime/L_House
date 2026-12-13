import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../local_agent.dart';
import '../mac_host.dart';
import '../models.dart';
import '../net/agent_client.dart';
import '../store.dart';
import '../update.dart';
import 'add_device.dart';
import 'update_dialog.dart';
import 'common.dart';
import 'device_edit_page.dart';
import 'profile_page.dart';

Future<void> addRoomDialog(BuildContext context, {Room? editing}) async {
  final ctrl = TextEditingController(text: editing?.name ?? '');
  var icon = editing?.icon ?? 'bed';
  final s = context.read<HomeStore>();
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => CupertinoAlertDialog(
        title: Text(editing == null ? 'Nouvelle pièce' : 'Modifier la pièce'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            children: [
              CupertinoTextField(
                controller: ctrl,
                autofocus: true,
                placeholder: 'Nom (ex. Cuisine)',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final e in roomIcons.entries)
                    GestureDetector(
                      onTap: () => set(() => icon = e.key),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: icon == e.key
                              ? CupertinoColors.activeBlue
                              : CupertinoColors.systemGrey5.resolveFrom(ctx),
                        ),
                        child: Icon(
                          e.value,
                          size: 18,
                          color: icon == e.key
                              ? CupertinoColors.white
                              : CupertinoColors.label.resolveFrom(ctx),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('OK'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || ctrl.text.trim().isEmpty) return;
  if (editing != null) {
    editing
      ..name = ctrl.text.trim()
      ..icon = icon;
    await s.save();
  } else {
    await s.addRoom(ctrl.text.trim(), icon);
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    return LargeTitlePage(
      title: 'Réglages',
      previousTitle: 'Maison',
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              if (s.profile != null)
                CupertinoListSection.insetGrouped(
                  backgroundColor: const Color(0x00000000),
                  header: const Text('Compte'),
                  children: [
                    CupertinoListTile(
                      leading: Avatar(profile: s.profile!, size: 30),
                      leadingSize: 30,
                      title: Text(s.profile!.name),
                      additionalInfo: const Text('Changer'),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () =>
                          Navigator.of(context, rootNavigator: true).push(
                            CupertinoPageRoute(
                              fullscreenDialog: true,
                              builder: (_) => const ProfilePickerPage(),
                            ),
                          ),
                    ),
                  ],
                ),
              CupertinoListSection.insetGrouped(
                backgroundColor: const Color(0x00000000),
                header: const Text('Pièces'),
                children: [
                  for (final r in s.rooms)
                    CupertinoListTile(
                      leading: Icon(
                        roomIcon(r),
                        color: CupertinoColors.systemOrange,
                      ),
                      title: Text(r.name),
                      additionalInfo: Text('${s.inRoom(r.id).length}'),
                      trailing: s.rooms.length > 1
                          ? CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: () => s.removeRoom(r),
                              child: const Icon(
                                CupertinoIcons.minus_circle_fill,
                                color: CupertinoColors.systemRed,
                                size: 22,
                              ),
                            )
                          : null,
                      onTap: () => addRoomDialog(context, editing: r),
                    ),
                  CupertinoListTile(
                    leading: const Icon(
                      CupertinoIcons.add_circled_solid,
                      color: CupertinoColors.activeGreen,
                    ),
                    title: const Text('Ajouter une pièce'),
                    onTap: () => addRoomDialog(context),
                  ),
                ],
              ),
              for (final k in DeviceKind.values)
                CupertinoListSection.insetGrouped(
                  backgroundColor: const Color(0x00000000),
                  header: Text(switch (k) {
                    DeviceKind.tv => 'Télévisions',
                    DeviceKind.light => 'Éclairage',
                    DeviceKind.computer => 'Ordinateurs',
                  }),
                  children: [
                    for (final d in s.ofKind(k))
                      CupertinoListTile(
                        leading: IconBadge(kindIcon(k), kindColor(k)),
                        title: Text(d.name),
                        subtitle: Text(
                          [
                            s.room(d.roomId)?.name ?? '',
                            if (d.ip.isNotEmpty) d.ip,
                          ].join(' · '),
                        ),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => openEditor(context, d),
                      ),
                    CupertinoListTile(
                      leading: const Icon(
                        CupertinoIcons.add_circled_solid,
                        color: CupertinoColors.activeGreen,
                      ),
                      title: Text(
                        k == DeviceKind.computer
                            ? 'Ajouter un ordinateur'
                            : 'Rechercher et ajouter',
                      ),
                      onTap: () => showAddDevice(context, k),
                    ),
                  ],
                ),
              CupertinoListSection.insetGrouped(
                backgroundColor: const Color(0x00000000),
                header: const Text('Hors de la maison'),
                footer: const Text(
                  'Adresse du décodeur ou du Raspberry Pi qui réveille le PC et la TV quand tu es en 5G (via Tailscale).',
                ),
                children: [
                  CupertinoListTile(
                    title: const Text('Relais de réveil'),
                    additionalInfo: Text(
                      s.wakeRelay.isEmpty ? 'Aucun' : s.wakeRelay,
                    ),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () => _editWakeRelay(context, s),
                  ),
                ],
              ),
              if (localAgentCode() case final code?)
                CupertinoListSection.insetGrouped(
                  backgroundColor: const Color(0x00000000),
                  header: Text(Platform.isMacOS ? 'Ce Mac' : 'Ce PC'),
                  footer: const Text(
                    'Saisis ce code sur tes autres appareils (menu ⋯ de l\'appareil › Code agent) pour le piloter à distance.',
                  ),
                  children: [
                    CupertinoListTile(
                      title: const Text('Code agent'),
                      additionalInfo: Text(code),
                      trailing: const Icon(CupertinoIcons.doc_on_doc),
                      onTap: () => Clipboard.setData(ClipboardData(text: code)),
                    ),
                    FutureBuilder<String?>(
                      future: lanAddress(),
                      builder: (context, snap) {
                        final url = snap.data == null
                            ? null
                            : 'http://${snap.data}:$kAgentPort';
                        return CupertinoListTile(
                          title: const Text('Web app iPhone'),
                          subtitle: const Text(
                            'Ouvre ce lien dans Safari, puis Partager › Sur l\'écran d\'accueil',
                          ),
                          additionalInfo: Text(url ?? '…'),
                          trailing: const Icon(CupertinoIcons.doc_on_doc),
                          onTap: url == null
                              ? null
                              : () => Clipboard.setData(ClipboardData(text: url)),
                        );
                      },
                    ),
                    CupertinoListTile(
                      title: const Text('État de l\'agent'),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () => _showAgentDiag(context, code),
                    ),
                    if (Platform.isMacOS) ...[
                      CupertinoListTile(
                        title: const Text('Autoriser l\'écran'),
                        additionalInfo: Text(macCanCapture() ? 'Oui' : 'Non'),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => openMacPrivacy('Privacy_ScreenCapture'),
                      ),
                      CupertinoListTile(
                        title: const Text('Autoriser le contrôle'),
                        additionalInfo: Text(macCanControl() ? 'Oui' : 'Non'),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => openMacPrivacy('Privacy_Accessibility'),
                      ),
                    ],
                  ],
                ),
              CupertinoListSection.insetGrouped(
                backgroundColor: const Color(0x00000000),
                header: const Text('À propos'),
                footer: const Text(
                  'Tout fonctionne en local, sur le Wi-Fi de la maison. Aucun compte ni serveur externe.',
                ),
                children: [
                  CupertinoListTile(
                    title: const Text('L House'),
                    additionalInfo: Text(
                      kBuild == 0 ? 'développement' : '1.0.$kBuild',
                    ),
                  ),
                  if (updatesSupported)
                    CupertinoListTile(
                      title: const Text('Rechercher une mise à jour'),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () => checkAndPrompt(context, quiet: false),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _editWakeRelay(BuildContext context, HomeStore s) async {
  final ctrl = TextEditingController(text: s.wakeRelay);
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('Relais de réveil'),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: CupertinoTextField(
          controller: ctrl,
          autofocus: true,
          placeholder: 'ex. 192.168.1.20 (vide = aucun)',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Annuler'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  if (ok == true) await s.setWakeRelay(ctrl.text);
}

/// Ce qui tourne dans l'agent de cet ordinateur (à regarder quand il rame).
Future<void> _showAgentDiag(BuildContext context, String code) async {
  String text;
  try {
    final st = await AgentClient('127.0.0.1', code).status();
    final d = (st['diag'] as Map?) ?? const {};
    text = [
      'Flux vidéo en cours : ${d['streams'] ?? '?'}',
      'Capture active : ${d['worker'] == true ? 'oui' : 'non'}',
      'Mémoire de l\'agent : ${d['memoryMb'] ?? '?'} Mo',
      if (d['gdiObjects'] != null) 'Objets GDI : ${d['gdiObjects']}',
    ].join('\n');
  } catch (e) {
    text = 'Agent injoignable : $e';
  }
  if (context.mounted) await showMessage(context, 'État de l\'agent', text);
}
