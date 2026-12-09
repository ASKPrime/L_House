import 'package:cupertino_ui/cupertino_ui.dart';

import '../update.dart';

/// « Une nouvelle version est disponible » → télécharge, installe, relance.
Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) {
  return showCupertinoDialog<void>(
    context: context,
    builder: (ctx) => _UpdateDialog(info: info),
  );
}

/// Vérifie et propose la mise à jour ; [quiet] : ne rien dire s'il n'y en a pas.
Future<void> checkAndPrompt(BuildContext context, {bool quiet = true}) async {
  final info = await checkForUpdate(force: !quiet);
  if (!context.mounted) return;
  if (info != null) return showUpdateDialog(context, info);
  if (!quiet) {
    await showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('L House est à jour'),
        content: Text(
          kBuild == 0 ? 'Version de développement.' : 'Version 1.0.$kBuild',
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _UpdateDialog extends StatefulWidget {
  final UpdateInfo info;
  const _UpdateDialog({required this.info});

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? progress;
  String? error;

  Future<void> _go() async {
    setState(() {
      progress = 0;
      error = null;
    });
    try {
      await installUpdate(widget.info, (p) {
        if (mounted) setState(() => progress = p);
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          progress = null;
          error = '$e'.replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = progress != null;
    return CupertinoAlertDialog(
      title: const Text('Une nouvelle version est disponible'),
      content: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              busy
                  ? 'Téléchargement… ${(progress! * 100).round()} %\nL House va se fermer puis se relancer.'
                  : 'L House ${widget.info.version}'
                        '${widget.info.notes.isEmpty ? '' : '\n${widget.info.notes}'}',
            ),
            if (busy) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 5,
                  child: LinearProgress(value: progress!),
                ),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(
                error!,
                style: const TextStyle(color: CupertinoColors.systemRed),
              ),
            ],
          ],
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Plus tard'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: busy ? null : _go,
          child: const Text('Mettre à jour'),
        ),
      ],
    );
  }
}

/// Barre de progression simple (blanc sur gris).
class LinearProgress extends StatelessWidget {
  final double value;
  const LinearProgress({super.key, required this.value});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (ctx, c) => Stack(
      children: [
        Container(color: const Color(0x33FFFFFF)),
        Container(
          width: c.maxWidth * value.clamp(0, 1),
          color: CupertinoColors.white,
        ),
      ],
    ),
  );
}
