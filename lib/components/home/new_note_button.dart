import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_chrome.dart';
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

  Widget _entry(String name, IconData icon, String label, VoidCallback onTap) =>
      MenuItemButton(
        key: Key('gn-new-$name'),
        style: const ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(230, 48)),
          padding: WidgetStatePropertyAll(.symmetric(horizontal: 16)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder()),
        ),
        leadingIcon: Icon(icon),
        onPressed: onTap,
        child: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: .w500),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 500;
    // the button keeps the app's color; its list is dark, like every menu
    return GnDark(
      child: Builder(builder: (context) => _menu(context, compact)),
    );
  }

  Widget _menu(BuildContext context, bool compact) {
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        _entry(
          'notebook',
          Symbols.menu_book_rounded,
          'Bloc de notas',
          () => _notebook(context),
        ),
        _entry(
          'quick',
          Symbols.edit_square_rounded,
          'Nota rápida',
          () => _quickNote(context),
        ),
        _entry('image', Symbols.image_rounded, 'Imagen', () => _image(context)),
        _entry(
          'folder',
          Symbols.folder_rounded,
          'Carpeta',
          () => _folder(context),
        ),
        const Divider(height: 8),
        _entry(
          'import',
          Symbols.download_rounded,
          'Importar',
          () => _import(context),
        ),
      ],
      builder: (context, controller, _) => Padding(
        padding: const .symmetric(horizontal: 4),
        // the one button with color
        child: FilledButton(
          key: const Key('gn-new'),
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: FilledButton.styleFrom(
            backgroundColor: GnColors.bar,
            foregroundColor: GnColors.on(GnColors.bar),
            iconColor: GnColors.on(GnColors.bar),
            padding: .symmetric(horizontal: compact ? 12 : 18),
          ),
          child: Row(
            mainAxisSize: .min,
            spacing: 6,
            children: [
              const Icon(Symbols.add_rounded, size: 20),
              if (!compact) const Text('Nuevo'),
              const Icon(Symbols.keyboard_arrow_down_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
