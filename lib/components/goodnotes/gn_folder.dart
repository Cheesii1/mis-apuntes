import 'dart:io';

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/goodnotes/folder_style.dart';

/// The drawing of a folder: a tab behind a front, in [color].
class GnFolderArt extends StatelessWidget {
  const new({super.key, required this.color, this.icon, this.corner});

  final Color color;
  final FaIconData? icon;

  /// Shown in the top right corner of the front.
  final Widget? corner;

  static const width = 130.0, height = 112.0;

  /// A shade of [color] that can be read on it.
  static Color inkOn(Color color) =>
      color.computeLuminance() < 0.1 ? Colors.white60 : Colors.black45;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _FolderPainter(color),
        child: Stack(
          children: [
            if (icon != null)
              Positioned.fill(
                top: height * 0.15,
                child: Center(
                  child: FaIcon(icon, size: 30, color: inkOn(color)),
                ),
              ),
            if (corner != null)
              Positioned(top: height * 0.15, right: 0, child: corner!),
          ],
        ),
      ),
    );
  }
}

class _FolderPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(width: w, height: h) = size;
    const r = 11.0;
    final step = h * 0.08;

    final back = Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(w * 0.36, 0)
      ..cubicTo(w * 0.45, 0, w * 0.45, step, w * 0.55, step)
      ..lineTo(w - r, step)
      ..quadraticBezierTo(w, step, w, step + r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..close();
    canvas.drawPath(
      back,
      Paint()..color = Color.lerp(color, Colors.black, 0.18)!,
    );

    final front = RRect.fromLTRBR(0, h * 0.15, w, h, const Radius.circular(r));
    canvas.drawRRect(
      front,
      Paint()
        ..shader = LinearGradient(
          begin: .topCenter,
          end: .bottomCenter,
          colors: [Color.lerp(color, Colors.white, 0.1)!, color],
        ).createShader(front.outerRect),
    );
    canvas.drawRRect(
      front.deflate(0.5),
      Paint()
        ..style = .stroke
        ..color = Colors.white24,
    );
  }

  @override
  bool shouldRepaint(_FolderPainter oldDelegate) => color != oldDelegate.color;
}

/// A folder with its name and date below, like in Goodnotes.
class GnFolderTile extends StatelessWidget {
  const new({
    super.key,
    required this.name,
    required this.style,
    required this.modified,
    required this.onTap,
    required this.onFavorite,
    required this.onMenu,
  });

  final String name;
  final GnFolderStyle style;
  final DateTime? modified;
  final VoidCallback onTap, onFavorite;

  /// Opens the menu of the folder at a position on screen.
  final ValueChanged<Offset> onMenu;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final textTheme = TextTheme.of(context);
    final color = style.shownColor;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: .opaque,
        onTap: onTap,
        onLongPressStart: (details) => onMenu(details.globalPosition),
        onSecondaryTapUp: (details) => onMenu(details.globalPosition),
        child: Column(
          mainAxisSize: .min,
          children: [
            GnFolderArt(
              color: color,
              icon: style.shownIcon,
              corner: IconButton(
                key: Key('gn-folder-star-$name'),
                tooltip: style.favorite
                    ? 'Quitar de favoritas'
                    : 'Marcar como favorita',
                visualDensity: .compact,
                iconSize: 22,
                onPressed: onFavorite,
                icon: Icon(
                  style.favorite ? Icons.star : Icons.star_border,
                  color: color.computeLuminance() < 0.5
                      ? Colors.white
                      : Colors.black54,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: .center,
              children: [
                const SizedBox(width: 24),
                Flexible(
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: .ellipsis,
                    textAlign: .center,
                    style: textTheme.titleSmall,
                  ),
                ),
                Builder(
                  builder: (context) => InkResponse(
                    key: Key('gn-folder-menu-$name'),
                    radius: 18,
                    onTap: () {
                      final box = context.findRenderObject()! as RenderBox;
                      onMenu(
                        box.localToGlobal(box.size.bottomCenter(Offset.zero)),
                      );
                    },
                    child: const Padding(
                      padding: .all(2),
                      child: Icon(Icons.keyboard_arrow_down, size: 20),
                    ),
                  ),
                ),
              ],
            ),
            if (modified != null)
              Padding(
                padding: const .only(top: 2),
                child: Text(
                  gnDate(modified!),
                  textAlign: .center,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum GnFolderAction { color, icon, rename, move, delete }

/// The menu of a folder.
Future<GnFolderAction?> showGnFolderMenu(
  BuildContext context,
  Offset position,
) {
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  PopupMenuItem<GnFolderAction> item(
    GnFolderAction action,
    IconData icon,
    String label, [
    Color color = Colors.white,
  ]) => PopupMenuItem(
    key: Key('gn-folder-action-${action.name}'),
    value: action,
    child: Row(
      spacing: 14,
      children: [
        Icon(icon, color: color, size: 22),
        Flexible(
          child: Text(
            label,
            overflow: .ellipsis,
            style: TextStyle(color: color),
          ),
        ),
      ],
    ),
  );

  return showMenu<GnFolderAction>(
    context: context,
    color: GnColors.panel,
    position: RelativeRect.fromRect(
      overlay.globalToLocal(position) & Size.zero,
      Offset.zero & overlay.size,
    ),
    items: [
      item(.color, Icons.palette_outlined, 'Personalizar color'),
      item(.icon, Icons.emoji_emotions_outlined, 'Definir icono'),
      const PopupMenuDivider(),
      item(.rename, Icons.edit_outlined, 'Cambiar nombre'),
      item(.move, Icons.drive_file_move_outline, 'Mover'),
      const PopupMenuDivider(),
      item(.delete, Icons.delete_outline, 'Eliminar', Colors.redAccent),
    ],
  );
}

/// Returns the name of the chosen icon, '' for none, or null if cancelled.
Future<String?> showGnIconPicker(
  BuildContext context, {
  required String? current,
}) => showDialog<String>(
  context: context,
  builder: (context) {
    Widget choice(String name, Widget icon) => InkWell(
      key: Key('gn-icon-${name.isEmpty ? 'none' : name}'),
      borderRadius: const .all(.circular(10)),
      onTap: () => Navigator.of(context).pop(name),
      child: Container(
        width: 52,
        height: 52,
        alignment: .center,
        decoration: BoxDecoration(
          borderRadius: const .all(.circular(10)),
          border: Border.all(
            color: (current ?? '') == name ? GnColors.accent : Colors.white24,
            width: (current ?? '') == name ? 3 : 1,
          ),
        ),
        child: icon,
      ),
    );

    return Theme(
      data: gnPanelTheme(),
      child: AlertDialog(
        title: const Text('Icono de la carpeta'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                choice('', const Icon(Icons.block, color: Colors.white54)),
                for (final MapEntry(:key, :value) in gnFolderIcons.entries)
                  choice(key, FaIcon(value, size: 22, color: Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  },
);

/// Asks where to put [folder]. Returns the new parent folder, '' for the
/// documents themselves, or null if cancelled.
Future<String?> showGnMoveFolderDialog(BuildContext context, String folder) =>
    showDialog<String>(
      context: context,
      builder: (context) =>
          Theme(data: gnPanelTheme(), child: _MoveFolderDialog(folder)),
    );

class _MoveFolderDialog extends StatelessWidget {
  const new(this.folder);

  final String folder;

  /// Every folder under [parent], each followed by the ones inside it.
  List<String> _findFolders(String parent) {
    final directory = Directory(FileManager.documentsDirectory + parent);
    final names = [
      for (final entity in directory.listSync())
        if (entity is Directory) p.basename(entity.path),
    ]..sort();
    return [
      for (final name in names)
        // not into itself
        if ('$parent/$name' != folder) ...[
          '$parent/$name',
          ..._findFolders('$parent/$name'),
        ],
    ];
  }

  Widget _destination(BuildContext context, String path, List<String> all) {
    final slash = folder.lastIndexOf('/');
    final here = path == folder.substring(0, slash);
    final name = folder.substring(slash + 1);
    final taken = !here && all.contains('$path/$name');
    final depth = path.isEmpty ? 0 : '/'.allMatches(path).length;
    return ListTile(
      key: Key('gn-move-to-$path'),
      enabled: !here && !taken,
      contentPadding: .only(left: 8 + depth * 20, right: 8),
      leading: Icon(
        path.isEmpty ? Icons.home_outlined : Icons.folder,
        color: path.isEmpty ? null : GnFolderStyle.read(path).shownColor,
      ),
      title: Text(path.isEmpty ? 'Documentos' : p.basename(path)),
      subtitle: here
          ? const Text('Está aquí ahora')
          : taken
          ? const Text('Ya hay una carpeta con ese nombre')
          : null,
      onTap: () => Navigator.of(context).pop(path),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _findFolders('');
    return AlertDialog(
      title: const Text('Mover carpeta a'),
      content: SizedBox(
        width: 360,
        height: 360,
        child: ListView(
          children: [
            for (final path in ['', ...all]) _destination(context, path, all),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
