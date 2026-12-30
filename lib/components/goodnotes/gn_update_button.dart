import 'package:material_ui/material_ui.dart';
import 'package:saber/data/app_name.dart';
import 'package:saber/components/goodnotes/gn_update_dialog.dart';
import 'package:saber/components/settings/settings_button.dart';
import 'package:saber/data/goodnotes/self_update.dart';

/// Looks for a new version of this app when tapped.
class GnUpdateButton extends StatefulWidget {
  const new({super.key, this.lookForNewer = GnSelfUpdate.lookForNewer});

  final Future<GnRelease?> Function() lookForNewer;

  @override
  State<GnUpdateButton> createState() => _GnUpdateButtonState();
}

class _GnUpdateButtonState extends State<GnUpdateButton> {
  var looking = false;

  Future<void> _look() async {
    setState(() => looking = true);
    GnRelease? release;
    String? message;
    try {
      release = await widget.lookForNewer();
      if (release == null) message = 'Ya tienes la última versión.';
    } catch (e) {
      GnSelfUpdate.log.info('Could not look for updates: $e');
      message = 'No se pudo comprobar. Revisa la conexión y vuelve a probar.';
    }
    if (!mounted) return;
    setState(() => looking = false);

    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } else {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => GnUpdateDialog(release: release!),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const installed = GnSelfUpdate.installedBuild;
    return SettingsButton(
      title: 'Buscar actualizaciones',
      subtitle: looking
          ? 'Comprobando…'
          : installed > 0
          ? 'Versión instalada: $installed'
          : appName,
      icon: Icons.system_update,
      onPressed: looking ? null : _look,
    );
  }
}
