import 'dart:async';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../share.dart';
import 'common.dart';
import 'theme.dart';

/// Onglet « Partage » : envoyer des fichiers entre les ordinateurs et le
/// téléphone. Tout arrive dans le dossier Téléchargements de l'appareil.
class SharePage extends StatefulWidget {
  const SharePage({super.key});

  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  Timer? _timer;
  bool _hover = false;

  bool get _desktop => !isPhoneApp;

  @override
  void initState() {
    super.initState();
    final c = context.read<ShareCenter>();
    if (_desktop) {
      c.refreshDesktop();
      _timer = Timer.periodic(
        const Duration(seconds: 4),
        (_) => c.refreshDesktop(),
      );
    } else {
      c.checkNow();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<List<ShareFile>> _pick() async {
    final picked = await FilePicker.pickFiles(dialogTitle: 'Fichiers à envoyer');
    return [
      for (final f in picked)
        ShareFile(
          f.name,
          await f.length() ?? 0,
          f.readAsByteStream,
        ),
    ];
  }

  Future<void> _sendTo(ShareTarget t, [List<ShareFile>? files]) async {
    final c = context.read<ShareCenter>();
    try {
      files ??= await _pick();
      if (files.isEmpty) return;
      HapticFeedback.lightImpact();
      await c.send(t, files);
      final failed = c.transfers.take(files.length).where((x) => x.error != null);
      if (failed.isNotEmpty && mounted) {
        await showMessage(context, 'Envoi impossible', failed.first.error);
      }
    } catch (e) {
      if (mounted) await showMessage(context, 'Envoi impossible', '$e');
    }
  }

  /// Fichiers glissés sur la fenêtre : choisir l'appareil.
  Future<void> _dropped(List<ShareFile> files) async {
    final targets = context.read<ShareCenter>().targets();
    if (files.isEmpty || targets.isEmpty) return;
    final t = targets.length == 1
        ? targets.first
        : await showCupertinoModalPopup<ShareTarget>(
            context: context,
            builder: (ctx) => CupertinoActionSheet(
              title: Text(
                files.length == 1
                    ? 'Envoyer « ${files.first.name} » à…'
                    : 'Envoyer ${files.length} fichiers à…',
              ),
              actions: [
                for (final t in targets)
                  CupertinoActionSheetAction(
                    onPressed: () => Navigator.pop(ctx, t),
                    child: Text(t.name),
                  ),
              ],
              cancelButton: CupertinoActionSheetAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annuler'),
              ),
            ),
          );
    if (t != null) await _sendTo(t, files);
  }

  void _openDownloads([String? file]) {
    if (Platform.isWindows) {
      Process.run('explorer', [
        if (file != null) '/select,$file' else _downloadsPath(),
      ]);
    } else if (Platform.isMacOS) {
      Process.run('open', [if (file != null) ...['-R', file] else _downloadsPath()]);
    }
  }

  String _downloadsPath() => Platform.isWindows
      ? '${Platform.environment['USERPROFILE']}\\Downloads'
      : '${Platform.environment['HOME']}/Downloads';

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ShareCenter>();
    final targets = c.targets();

    final page = LargeTitlePage(
      title: 'Partage',
      onRefresh: _desktop ? c.refreshDesktop : c.checkNow,
      trailing: _desktop
          ? CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _openDownloads,
              child: const Icon(
                CupertinoIcons.folder,
                color: CupertinoColors.systemGrey,
              ),
            )
          : null,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            child: Text(
              _desktop
                  ? 'Touche un appareil ou glisse des fichiers ici. Ils arrivent '
                        'dans ses Téléchargements.'
                  : 'Touche un appareil pour lui envoyer des fichiers. Ceux '
                        'qu\'on t\'envoie arrivent dans Téléchargements tant que '
                        'l\'app est ouverte.',
              style: const TextStyle(fontSize: 15, color: kSecondary),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SectionTitle('Envoyer à')),
        if (targets.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Aucun appareil. Ajoute un ordinateur avec son code d\'agent'
                '; le téléphone apparaît dès que l\'app y est ouverte.',
                style: TextStyle(color: kSecondary),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid.extent(
              maxCrossAxisExtent: 190,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.25,
              children: [
                for (final t in targets)
                  _TargetTile(target: t, onTap: () => _sendTo(t)),
              ],
            ),
          ),
        if (c.transfers.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionTitle('Transferts')),
          SliverList.builder(
            itemCount: c.transfers.length,
            itemBuilder: (_, i) => _TransferRow(c.transfers[i]),
          ),
        ],
        if (_desktop && c.receivedOnPc.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionTitle('Reçus sur cet ordinateur')),
          SliverList.builder(
            itemCount: c.receivedOnPc.length,
            itemBuilder: (_, i) {
              final f = c.receivedOnPc[i];
              return _FileRow(
                icon: CupertinoIcons.arrow_down_circle_fill,
                name: '${f['name']}',
                detail: [
                  formatSize((f['size'] as num?)?.toInt() ?? 0),
                  if ('${f['from']}'.isNotEmpty) 'de ${f['from']}',
                ].join(' · '),
                onTap: () => _openDownloads('${f['path']}'),
              );
            },
          ),
        ],
      ],
    );

    if (!_desktop) return page;
    return DropTarget(
      acceptedKinds: const {DropItemKind.file},
      onEnter: (_) => setState(() => _hover = true),
      onLeave: () => setState(() => _hover = false),
      onDrop: (d) {
        setState(() => _hover = false);
        final files = <ShareFile>[
          for (final item in d.items.whereType<DropFileItem>())
            if (item.localPath != null) ShareFile.path(item.localPath!),
        ];
        // Le choix de l'appareil se fait après le dépôt.
        Future.microtask(() => _dropped(files));
      },
      child: Stack(
        children: [
          page,
          if (_hover)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  margin: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0x330A84FF),
                    border: Border.all(color: const Color(0xFF0A84FF), width: 2),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Center(
                    child: Text(
                      'Dépose pour envoyer',
                      style: TextStyle(
                        color: CupertinoColors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TargetTile extends StatelessWidget {
  final ShareTarget target;
  final VoidCallback onTap;
  const _TargetTile({required this.target, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final icon = target.isPhone
        ? CupertinoIcons.device_phone_portrait
        : target.name.toLowerCase().contains('mac')
        ? CupertinoIcons.device_laptop
        : CupertinoIcons.desktopcomputer;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kSurface,
          border: Border.all(color: kBorder),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBadge(
              icon,
              target.online ? const Color(0xFF0A84FF) : const Color(0xFF48484A),
              size: 38,
            ),
            const Spacer(),
            Text(
              target.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: CupertinoColors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              target.online
                  ? 'Prêt à recevoir'
                  : target.isPhone
                  ? 'Recevra à l\'ouverture de l\'app'
                  : 'Hors ligne',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransferRow extends StatelessWidget {
  final Transfer t;
  const _TransferRow(this.t);

  @override
  Widget build(BuildContext context) {
    final String detail;
    if (t.error != null) {
      detail = t.error!;
    } else if (t.finished) {
      detail = t.incoming
          ? 'Reçu de ${t.peer} · dans Téléchargements'
          : 'Envoyé à ${t.peer}';
    } else {
      detail =
          '${t.incoming ? 'De' : 'Vers'} ${t.peer} · '
          '${formatSize(t.done)} sur ${formatSize(t.total)}';
    }
    return _FileRow(
      icon: t.error != null
          ? CupertinoIcons.exclamationmark_circle_fill
          : t.incoming
          ? CupertinoIcons.arrow_down_circle_fill
          : CupertinoIcons.arrow_up_circle_fill,
      iconColor: t.error != null
          ? CupertinoColors.systemRed
          : t.finished
          ? CupertinoColors.systemGreen
          : const Color(0xFF0A84FF),
      name: t.name,
      detail: detail,
      progress: t.finished ? null : t.progress,
    );
  }
}

class _FileRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String name;
  final String detail;
  final double? progress;
  final VoidCallback? onTap;
  const _FileRow({
    required this.icon,
    required this.name,
    required this.detail,
    this.iconColor = CupertinoColors.systemGreen,
    this.progress,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: CupertinoColors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kSecondary, fontSize: 13),
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: SizedBox(
                        height: 5,
                        child: Stack(
                          children: [
                            Container(color: kSurfaceHi),
                            FractionallySizedBox(
                              widthFactor: progress!.clamp(0.0, 1.0),
                              child: Container(color: const Color(0xFF0A84FF)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
