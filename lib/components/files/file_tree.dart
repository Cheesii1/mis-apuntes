import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/goodnotes/folder_style.dart';
import 'package:saber/data/routes.dart';

/// The folders, listed in the sidebar with their own colors. Notes are not
/// listed here: they are already on screen.
class const FileTree({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final written = useStream(
      FileManager.fileWriteStream.stream,
      preserveState: true,
    );
    final folders = useFuture(
      useMemoized(
        () async =>
            (await FileManager.getChildrenOfDirectory('/'))?.directories ??
            const <String>[],
        [written.data],
      ),
      preserveState: true,
    ).data;
    if (folders == null || folders.isEmpty) return const SizedBox.shrink();

    final colors = ColorScheme.of(context);
    return ListView(
      padding: .zero,
      children: [
        for (final folder in folders)
          InkWell(
            key: Key('gn-sidebar-folder-$folder'),
            borderRadius: const .all(.circular(10)),
            onTap: () => context.go(HomeRoutes.browseFilePath('/$folder')),
            child: Padding(
              padding: const .symmetric(horizontal: 12, vertical: 9),
              child: Row(
                spacing: 12,
                children: [
                  Icon(
                    Symbols.folder_rounded,
                    fill: 1,
                    size: 20,
                    color: GnFolderStyle.read('/$folder').shownColor,
                  ),
                  Expanded(
                    child: Text(
                      folder,
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: TextStyle(fontSize: 14, color: colors.onSurface),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
