import 'package:material_ui/material_ui.dart';
import 'package:saber/components/home/new_folder_dialog.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/goodnotes/folder_style.dart';

/// Asks in which folder of the library to keep a document opened from outside.
/// Returns the folder, ending in `/`, or null if the reader gives up.
Future<String?> showGnSaveToDialog(
  BuildContext context, {
  required String name,
}) => showDialog<String>(
  context: context,
  // leaving it by mistake would lose the document that was being opened
  barrierDismissible: false,
  builder: (context) => _SaveToDialog(name),
);

class _SaveToDialog extends StatefulWidget {
  const new(this.name);

  final String name;

  @override
  State<_SaveToDialog> createState() => _SaveToDialogState();
}

class _SaveToDialogState extends State<_SaveToDialog> {
  /// The folder shown, ending in `/`.
  var folder = '/';

  /// The folders inside it, favorites first.
  var folders = <String>[];
  var styles = <String, GnFolderStyle>{};

  @override
  void initState() {
    super.initState();
    _show('/');
  }

  Future<void> _show(String next) async {
    final children = await FileManager.getChildrenOfDirectory(next);
    if (!mounted) return;
    final names = children?.directories ?? const [];
    final looks = {
      for (final name in names) name: GnFolderStyle.read('$next$name'),
    };
    setState(() {
      folder = next;
      styles = looks;
      folders = [
        for (final favorite in [true, false])
          for (final name in names)
            if (looks[name]!.favorite == favorite) name,
      ];
    });
  }

  void _up() => _show(
    folder.substring(0, folder.lastIndexOf('/', folder.length - 2) + 1),
  );

  void _newFolder() => showDialog<void>(
    context: context,
    builder: (context) => NewFolderDialog(
      createFolder: (name) async {
        final parent = folder;
        await FileManager.createFolder('$parent$name');
        // straight into it, as it was made for this document
        await _show('$parent$name/');
      },
      doesFolderExist: folders.contains,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final textTheme = TextTheme.of(context);
    final atRoot = folder == '/';
    return AlertDialog(
      title: const Text('Guardar en…'),
      content: SizedBox(
        width: 380,
        height: 380,
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Text(
              widget.name,
              maxLines: 2,
              overflow: .ellipsis,
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (!atRoot)
                  IconButton(
                    key: const Key('gn-save-to-up'),
                    tooltip: 'Volver atrás',
                    onPressed: _up,
                    icon: const Icon(Icons.arrow_back),
                  ),
                Expanded(
                  child: Text(
                    atRoot
                        ? 'Documentos'
                        : folder.substring(1, folder.length - 1),
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Nueva carpeta',
                  onPressed: _newFolder,
                  icon: const Icon(Icons.create_new_folder_outlined),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: folders.isEmpty
                  ? Center(
                      child: Text(
                        'No hay carpetas aquí',
                        style: textTheme.bodySmall,
                      ),
                    )
                  : Material(
                      type: .transparency,
                      child: ListView(
                        key: const Key('gn-save-to-folders'),
                        children: [
                          for (final name in folders)
                            ListTile(
                              leading: Icon(
                                Icons.folder,
                                color: styles[name]!.shownColor,
                              ),
                              title: Text(name),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _show('$folder$name/'),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(folder),
          child: const Text('Guardar aquí'),
        ),
      ],
    );
  }
}
