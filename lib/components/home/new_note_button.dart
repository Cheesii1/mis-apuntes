import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_new_note_dialog.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/home/new_folder_dialog.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/routes.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

/// The "New" button on top of the home screens, with its list of things to
/// make, as in Goodnotes.
class NewNoteButton extends StatelessWidget {
  const new({
    super.key,
    this.path,
    this.createFolder,
    this.doesFolderExist,
    this.pickImage = _pickImage,
  });

  /// The folder on screen.
  final String? path;

  /// The folder screen makes folders itself, to show them at once.
  final void Function(String)? createFolder;
  final bool Function(String)? doesFolderExist;

  /// Returns the path of the chosen picture.
  final Future<String?> Function() pickImage;

  static Future<String?> _pickImage() async =>
      (await FilePicker.pickFile(type: FileType.image))?.path;

  Future<String> _newPath() => FileManager.newFilePath('${path ?? ''}/');

  Future<void> _notebook(BuildContext context) async {
    final note = await showGnNewNoteDialog(context);
    if (note == null) return;
    final filePath = await note.create(path ?? '');
    if (!context.mounted) return;
    unawaited(context.push(RoutePaths.editFilePath(filePath)));
  }

  Future<void> _quickNote(BuildContext context) async {
    if (path == null) {
      unawaited(context.push(RoutePaths.edit));
      return;
    }
    final filePath = await _newPath();
    if (!context.mounted) return;
    unawaited(context.push(RoutePaths.editFilePath(filePath)));
  }

  Future<void> _image(BuildContext context) async {
    final image = await pickImage();
    if (image == null) return;
    final filePath = await _newPath();
    if (!context.mounted) return;
    unawaited(context.push(RoutePaths.editImportImage(filePath, image)));
  }

  Future<void> _folder(BuildContext context) => showDialog(
    context: context,
    builder: (dialogContext) => NewFolderDialog(
      createFolder:
          createFolder ??
          (name) async {
            await FileManager.createFolder('${path ?? ''}/$name');
            // shows the folder that was just made
            if (context.mounted) {
              context.go(HomeRoutes.browseFilePath(path ?? '/'));
            }
          },
      doesFolderExist:
          doesFolderExist ??
          (name) => FileManager.doesDirectoryExist('${path ?? ''}/$name'),
    ),
  );

  Future<void> _import(BuildContext context) async {
    final file = await FilePicker.pickFile(type: FileType.any);
    final filePath = file?.path;
    if (file == null || filePath == null) return;
    final lower = filePath.toLowerCase();

    if (lower.endsWith('.sbn') ||
        lower.endsWith('.sbn2') ||
        lower.endsWith('.sba')) {
      final imported = await FileManager.importFile(filePath, '${path ?? ''}/');
      if (imported == null || !context.mounted) return;
      unawaited(context.push(RoutePaths.editFilePath(imported)));
    } else if (lower.endsWith('.pdf')) {
      if (!Editor.canRasterPdf) return;
      final name = file.name.substring(0, file.name.length - '.pdf'.length);
      final notePath = await FileManager.suffixFilePathToMakeItUnique(
        '${path ?? ''}/$name',
      );
      if (!context.mounted) return;
      unawaited(context.push(RoutePaths.editImportPdf(notePath, filePath)));
    } else if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.home.invalidFormat)));
    }
  }

  Widget _entry(
    String name,
    IconData icon,
    String label,
    VoidCallback onTap, {
    required GnInk ink,
  }) => MenuItemButton(
    key: Key('gn-new-$name'),
    style: const ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(230, 52)),
    ),
    leadingIcon: GnIconTile(ink: ink, size: 36, child: Icon(icon)),
    onPressed: onTap,
    child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: .w700)),
  );

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 500;
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        _entry(
          'notebook',
          Symbols.menu_book_rounded,
          'Bloc de notas',
          () => _notebook(context),
          ink: .blue,
        ),
        _entry(
          'quick',
          Symbols.edit_square_rounded,
          'Nota rápida',
          () => _quickNote(context),
          ink: .violet,
        ),
        _entry(
          'image',
          Symbols.image_rounded,
          'Imagen',
          () => _image(context),
          ink: .teal,
        ),
        _entry(
          'folder',
          Symbols.folder_rounded,
          'Carpeta',
          () => _folder(context),
          ink: .orange,
        ),
        const Divider(height: 8),
        _entry(
          'import',
          Symbols.download_rounded,
          'Importar',
          () => _import(context),
          ink: .green,
        ),
      ],
      builder: (context, controller, _) => Padding(
        padding: const .symmetric(horizontal: 4),
        child: FilledButton(
          key: const Key('gn-new'),
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          // the same shape and height as the keys beside it
          style:
              gnKeyStyle(
                ColorScheme.of(context),
                ColorScheme.of(context).primary,
                solid: true,
                lip: 4,
                radius: 14,
              ).copyWith(
                minimumSize: const WidgetStatePropertyAll(
                  Size(0, GnButton.height),
                ),
                padding: WidgetStatePropertyAll(
                  .fromLTRB(compact ? 10 : 18, 0, compact ? 10 : 18, 4),
                ),
                textStyle: WidgetStatePropertyAll(
                  TextTheme.of(context).labelLarge
                      ?.copyWith(fontSize: 15, fontWeight: .w800),
                ),
              ),
          child: Row(
            mainAxisSize: .min,
            spacing: 6,
            children: [
              const Icon(Symbols.add_rounded, size: 20, weight: 600),
              if (!compact) const Text('Nuevo'),
              const Icon(Symbols.keyboard_arrow_down_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
