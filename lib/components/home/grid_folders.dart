import 'dart:math';

import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_color_popup.dart';
import 'package:saber/components/goodnotes/gn_folder.dart';
import 'package:saber/components/home/delete_folder_button.dart';
import 'package:saber/components/home/new_folder_dialog.dart';
import 'package:saber/components/home/rename_folder_button.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/goodnotes/folder_style.dart';
import 'package:saber/i18n/strings.g.dart';

class GridFolders extends StatefulWidget {
  const new({
    super.key,
    required this.path,
    required this.isAtRoot,
    required this.onTap,
    required this.createFolder,
    required this.renameFolder,
    required this.isFolderEmpty,
    required this.deleteFolder,
    required this.doesFolderExist,
    required this.folders,
    this.onMoved,
    this.showNavigationCards = true,
  });

  /// The folder that holds [folders], empty or `/` at the root.
  final String path;

  final bool isAtRoot;
  final Function(String) onTap;

  final void Function(String) createFolder;
  final bool Function(String) doesFolderExist;
  final Future<void> Function(String oldName, String newName) renameFolder;
  final Future<bool> Function(String) isFolderEmpty;
  final Future<void> Function(String) deleteFolder;

  final List<String> folders;

  /// Called after a folder has been moved somewhere else.
  final VoidCallback? onMoved;

  /// Whether to show the cards to go back and to make a new folder.
  final bool showNavigationCards;

  @override
  State<GridFolders> createState() => _GridFoldersState();
}

class _GridFoldersState extends State<GridFolders> {
  String get _parent => widget.path.replaceAll(RegExp(r'/+$'), '');

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<void> _openMenu(
    String name,
    GnFolderStyle style,
    Offset position,
  ) async {
    final folder = '$_parent/$name';
    final action = await showGnFolderMenu(context, position);
    if (action == null || !mounted) return;

    switch (action) {
      case .color:
        final color = await showGnColorPopup(
          context,
          title: 'Color de la carpeta',
          current: style.shownColor,
          presets: gnFolderColors,
        );
        if (color != null) await style.withColor(color).save(folder);
      case .icon:
        final icon = await showGnIconPicker(context, current: style.icon);
        if (icon != null) {
          await style.withIcon(icon.isEmpty ? null : icon).save(folder);
        }
      case .rename:
        await showRenameFolderDialog(
          context,
          folderName: name,
          doesFolderExist: widget.doesFolderExist,
          renameFolder: (newName) => widget.renameFolder(name, newName),
        );
      case .move:
        final parent = await showGnMoveFolderDialog(context, folder);
        if (parent == null) return;
        await FileManager.moveDirectory(folder, parent.isEmpty ? '/' : parent);
        widget.onMoved?.call();
      case .delete:
        await showDeleteFolderDialog(
          context,
          folderName: name,
          deleteFolder: widget.deleteFolder,
          isFolderEmpty: widget.isFolderEmpty,
        );
    }
    _redraw();
  }

  Widget _folder(String name, GnFolderStyle style) => GnFolderTile(
    key: ValueKey(name),
    name: name,
    style: style,
    modified: GnFolderStyle.modified('$_parent/$name'),
    onTap: () => widget.onTap(name),
    onFavorite: () async {
      await style.withFavorite(!style.favorite).save('$_parent/$name');
      _redraw();
    },
    onMenu: (position) => _openMenu(name, style, position),
  );

  Widget _navigation({
    required String label,
    required FaIconData icon,
    required VoidCallback onTap,
  }) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      behavior: .opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: .min,
        children: [
          GnFolderArt(color: Colors.grey.withValues(alpha: 0.35), icon: icon),
          const SizedBox(height: 8),
          Text(label, textAlign: .center),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final styles = {
      for (final name in widget.folders)
        name: GnFolderStyle.read('$_parent/$name'),
    };
    final tiles = <Widget Function()>[
      if (widget.showNavigationCards && !widget.isAtRoot)
        () => _navigation(
          label: t.home.backFolder,
          icon: FontAwesomeIcons.arrowLeft,
          onTap: () => widget.onTap('..'),
        ),
      if (widget.showNavigationCards)
        () => _navigation(
          label: t.home.newFolder.newFolder,
          icon: FontAwesomeIcons.plus,
          onTap: () => showDialog(
            context: context,
            builder: (context) => NewFolderDialog(
              createFolder: widget.createFolder,
              doesFolderExist: widget.doesFolderExist,
            ),
          ),
        ),
      // favorites first
      for (final favorite in [true, false])
        for (final name in widget.folders)
          if (styles[name]!.favorite == favorite)
            () => _folder(name, styles[name]!),
    ];

    return SliverPadding(
      padding: const .symmetric(horizontal: 12, vertical: 8),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) => SliverAlignedGrid.count(
          crossAxisCount: max(2, constraints.crossAxisExtent ~/ 170),
          mainAxisSpacing: 20,
          crossAxisSpacing: 8,
          itemCount: tiles.length,
          itemBuilder: (context, index) => tiles[index](),
        ),
      ),
    );
  }
}
