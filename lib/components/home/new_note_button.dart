import 'package:file_picker/file_picker.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_new_note_dialog.dart';
import 'package:saber/components/home/new_folder_dialog.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/routes.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

class NewNoteButton extends StatefulWidget {
  const new({
    super.key,
    required this.cupertino,
    this.path,
    this.createFolder,
    this.doesFolderExist,
  });

  final bool cupertino;
  final String? path;

  /// With both of these, the button can also make folders.
  final void Function(String)? createFolder;
  final bool Function(String)? doesFolderExist;

  @override
  State<NewNoteButton> createState() => _NewNoteButtonState();
}

class _NewNoteButtonState extends State<NewNoteButton> {
  final ValueNotifier<bool> isDialOpen = ValueNotifier(false);

  @override
  Widget build(BuildContext context) {
    const materialBorderRadius = BorderRadius.all(.circular(16));
    return SpeedDial(
      spacing: 3,
      mini: true,
      openCloseDial: isDialOpen,
      childPadding: const .all(5),
      spaceBetweenChildren: 4,
      switchLabelPosition: Directionality.of(context) == .rtl,
      shape: widget.cupertino
          ? const CircleBorder()
          : const RoundedRectangleBorder(borderRadius: materialBorderRadius),
      dialRoot: (context, open, toggleChildren) {
        final colors = ColorScheme.of(context);
        return Tooltip(
          message: t.home.tooltips.newNote,
          child: FilledButton.icon(
            onPressed: toggleChildren,
            icon: const Icon(Symbols.add_rounded, size: 22, weight: 500),
            label: const Text('Nueva'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 52),
              padding: const .symmetric(horizontal: 22),
              elevation: 3,
              shadowColor: colors.primary,
              shape: const RoundedRectangleBorder(
                borderRadius: materialBorderRadius,
              ),
              textStyle: TextTheme.of(context).labelLarge
                  ?.copyWith(fontSize: 15, fontWeight: .w600),
            ),
          ),
        );
      },
      children: [
        if (widget.createFolder != null && widget.doesFolderExist != null)
          SpeedDialChild(
            child: const Icon(Symbols.create_new_folder_rounded),
            label: 'Carpeta',
            onTap: () => showDialog(
              context: context,
              builder: (context) => NewFolderDialog(
                createFolder: widget.createFolder!,
                doesFolderExist: widget.doesFolderExist!,
              ),
            ),
          ),
        SpeedDialChild(
          child: const Icon(Symbols.menu_book_rounded),
          label: 'Bloc de notas',
          onTap: () async {
            final note = await showGnNewNoteDialog(context);
            if (note == null) return;
            final path = await note.create(widget.path ?? '');
            if (!context.mounted) return;
            context.push(RoutePaths.editFilePath(path));
          },
        ),
        SpeedDialChild(
          child: const Icon(Symbols.edit_rounded),
          label: 'Nota rápida',
          onTap: () async {
            if (widget.path == null) {
              context.push(RoutePaths.edit);
            } else {
              final newFilePath = await FileManager.newFilePath(
                '${widget.path}/',
              );
              if (!context.mounted) return;
              context.push(RoutePaths.editFilePath(newFilePath));
            }
          },
        ),
        SpeedDialChild(
          child: const Icon(Symbols.upload_file_rounded),
          label: t.home.create.importNote,
          onTap: () async {
            final file = await FilePicker.pickFile(type: FileType.any);
            if (file == null) return;

            final filePath = file.path;
            final fileName = file.name;
            if (filePath == null) return;

            if (filePath.toLowerCase().endsWith('.sbn') ||
                filePath.toLowerCase().endsWith('.sbn2') ||
                filePath.toLowerCase().endsWith('.sba')) {
              final path = await FileManager.importFile(
                filePath,
                '${widget.path ?? ''}/',
              );
              if (path == null) return;
              if (!context.mounted) return;

              context.push(RoutePaths.editFilePath(path));
            } else if (filePath.toLowerCase().endsWith('.pdf')) {
              if (!Editor.canRasterPdf) return;
              if (!mounted) return;

              final fileNameWithoutExtension = fileName.substring(
                0,
                fileName.length - '.pdf'.length,
              );
              final sbnFilePath =
                  await FileManager.suffixFilePathToMakeItUnique(
                    '${widget.path ?? ''}/$fileNameWithoutExtension',
                  );
              if (!context.mounted) return;

              context.push(RoutePaths.editImportPdf(sbnFilePath, filePath));
            } else {
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(t.home.invalidFormat)));
              }
              throw 'Invalid file type';
            }
          },
        ),
      ],
    );
  }
}
