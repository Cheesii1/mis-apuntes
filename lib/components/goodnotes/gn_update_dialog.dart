import 'package:material_ui/material_ui.dart';
import 'package:saber/data/goodnotes/self_update.dart';

/// Says there is a new version and installs it with one tap.
class GnUpdateDialog extends StatefulWidget {
  const new({super.key, required this.release});

  final GnRelease release;

  static var _checked = false;

  /// Looks for an update once per run of the app and offers it.
  static Future<void> showIfNewer(BuildContext context) async {
    if (_checked) return;
    _checked = true;
    final release = await GnSelfUpdate.check();
    if (release == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => GnUpdateDialog(release: release),
    );
  }

  @override
  State<GnUpdateDialog> createState() => _GnUpdateDialogState();
}

class _GnUpdateDialogState extends State<GnUpdateDialog> {
  double? progress;
  String? error;

  Future<void> _update() async {
    setState(() {
      progress = 0;
      error = null;
    });
    try {
      final installer = await GnSelfUpdate.download(
        widget.release,
        onProgress: (value) {
          if (mounted) setState(() => progress = value);
        },
      );
      if (!await GnSelfUpdate.install(installer)) {
        throw Exception('the installer did not open');
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      GnSelfUpdate.log.warning('Update failed: $e');
      if (!mounted) return;
      setState(() {
        progress = null;
        error = 'No se pudo actualizar. Revisa la conexión y vuelve a probar.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = progress != null;
    return AlertDialog(
      title: const Text('Hay una versión nueva'),
      content: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        children: [
          if (widget.release.notes.isNotEmpty) Text(widget.release.notes),
          if (busy) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: progress == 0 ? null : progress),
          ],
          if (error case final error?) ...[
            const SizedBox(height: 16),
            Text(error, style: TextStyle(color: ColorScheme.of(context).error)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Más tarde'),
        ),
        FilledButton(
          onPressed: busy ? null : _update,
          child: const Text('Actualizar'),
        ),
      ],
    );
  }
}
