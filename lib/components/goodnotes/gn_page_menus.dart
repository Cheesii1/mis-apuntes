import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_background_preview.dart';
import 'package:saber/components/goodnotes/gn_add_page_panel.dart';
import 'package:saber/components/goodnotes/gn_dropdown.dart';
import 'package:saber/data/goodnotes/paper.dart';
import 'package:sbn/canvas_background_pattern.dart';

/// Where the new page comes from.
enum GnAddKind { current, templates, image, pdf }

typedef GnAddPageChoice = ({GnAddKind kind, GnInsertAt at});

/// The menu of the "add page" button. Pops with a [GnAddPageChoice].
class GnAddPageMenu extends StatefulWidget {
  const new({
    super.key,
    required this.pattern,
    required this.color,
    required this.pageSize,
    required this.lineHeight,
    required this.lineThickness,
    required this.canImportPdf,
    this.initialAt = GnInsertAt.after,
  });

  final GnInsertAt initialAt;

  /// The paper of the current page, offered as it is.
  final CanvasBackgroundPattern pattern;
  final Color? color;
  final Size pageSize;
  final int lineHeight, lineThickness;
  final bool canImportPdf;

  @override
  State<GnAddPageMenu> createState() => _GnAddPageMenuState();
}

class _GnAddPageMenuState extends State<GnAddPageMenu> {
  late var at = widget.initialAt;

  void _pop(GnAddKind kind) =>
      Navigator.of(context).pop<GnAddPageChoice>((kind: kind, at: at));

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      const GnMenuTitle('Añadir página'),
      Padding(
        padding: const .symmetric(horizontal: 12),
        child: SegmentedButton<GnInsertAt>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            padding: WidgetStatePropertyAll(.symmetric(horizontal: 4)),
          ),
          segments: const [
            ButtonSegment(
              value: .before,
              label: Text('Antes', key: Key('gn-insert-before')),
            ),
            ButtonSegment(
              value: .after,
              label: Text('Después', key: Key('gn-insert-after')),
            ),
            ButtonSegment(
              value: .last,
              label: Text('Al final', key: Key('gn-insert-last')),
            ),
          ],
          selected: {at},
          onSelectionChanged: (value) => setState(() => at = value.first),
        ),
      ),
      const GnMenuSection('Plantilla actual'),
      Center(
        child: InkWell(
          key: const Key('gn-add-current'),
          borderRadius: const .all(.circular(10)),
          onTap: () => _pop(.current),
          child: Padding(
            padding: const .all(6),
            child: Column(
              spacing: 6,
              children: [
                SizedBox(
                  height: 116,
                  child: FittedBox(
                    child: CanvasBackgroundPreview(
                      selected: true,
                      invert: false,
                      backgroundColor: widget.color,
                      backgroundPattern: widget.pattern,
                      backgroundImage: null,
                      pageSize: widget.pageSize,
                      lineHeight: widget.lineHeight,
                      lineThickness: widget.lineThickness,
                    ),
                  ),
                ),
                Text(
                  paperOf(widget.pageSize)?.$1.label ?? 'Igual que esta',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
        ),
      ),
      const Divider(height: 8),
      GnMenuItem(
        key: const Key('gn-add-templates'),
        icon: Symbols.dashboard_customize_rounded,
        label: 'Más plantillas…',
        onTap: () => _pop(.templates),
      ),
      GnMenuItem(
        key: const Key('gn-add-image'),
        icon: Symbols.add_photo_alternate_rounded,
        label: 'Página con una imagen',
        onTap: () => _pop(.image),
      ),
      if (widget.canImportPdf)
        GnMenuItem(
          key: const Key('gn-add-pdf'),
          icon: Symbols.download_rounded,
          label: 'Importar PDF',
          onTap: () => _pop(.pdf),
        ),
    ],
  );
}

/// What the share button can do with the document.
enum GnShareAction { send, pdf, png, sba }

/// The menu of the share button. Pops with a [GnShareAction].
class const GnShareMenu({super.key, required final bool canSend})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    void pop(GnShareAction action) => Navigator.of(context).pop(action);

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        const GnMenuTitle('Compartir y exportar'),
        if (canSend) ...[
          GnMenuItem(
            key: const Key('gn-share-send'),
            icon: Symbols.share_rounded,
            label: 'Compartir…',
            subtitle: 'Enviar el PDF a otra app o persona',
            onTap: () => pop(.send),
          ),
          const Divider(height: 8),
        ],
        GnMenuItem(
          key: const Key('gn-export-pdf'),
          icon: Symbols.picture_as_pdf_rounded,
          label: 'Exportar como PDF',
          subtitle: 'Guardar en una carpeta',
          onTap: () => pop(.pdf),
        ),
        GnMenuItem(
          key: const Key('gn-export-png'),
          icon: Symbols.image_rounded,
          label: 'Esta página como imagen',
          onTap: () => pop(.png),
        ),
        GnMenuItem(
          key: const Key('gn-export-sba'),
          icon: Symbols.backup_rounded,
          label: 'Copia editable (.sba)',
          onTap: () => pop(.sba),
        ),
      ],
    );
  }
}

/// What the three-dots menu does with the current page.
enum GnPageAction {
  stickers,
  laser,
  fingerDrawing,
  bookmark,
  outline,
  duplicate,
  template,
  goTo,
  background,
  deleteItems,
  clear,
  delete,
  clearAll,
  watchServer,
}

/// The three-dots menu, about the current page. Pops with a [GnPageAction].
class GnPageMenu extends StatelessWidget {
  const new({
    super.key,
    required this.pageIndex,
    required this.pageCount,
    required this.bookmarked,
    required this.inOutline,
    required this.readOnly,
    required this.hasBackgroundImage,
    required this.hasContent,
    required this.canDelete,
    required this.documentIsEmpty,
    this.watching,
    this.tools = false,
    this.fingerDrawing,
    this.laserInUse = false,
  });

  /// Whether to offer the tools that are not in the bar.
  final bool tools;

  /// Whether the finger draws, or null if that isn't offered.
  final bool? fingerDrawing;
  final bool laserInUse;

  final int pageIndex, pageCount;
  final bool bookmarked, inOutline, readOnly;
  final bool hasBackgroundImage, hasContent, canDelete, documentIsEmpty;

  /// Whether the note follows the server's copy, or null without a server.
  final bool? watching;

  @override
  Widget build(BuildContext context) {
    Widget item(
      GnPageAction action,
      String key,
      IconData icon,
      String label, {
      bool enabled = true,
      bool destructive = false,
      String? trailing,
    }) => GnMenuItem(
      key: Key(key),
      icon: icon,
      label: label,
      trailing: trailing,
      destructive: destructive,
      onTap: enabled ? () => Navigator.of(context).pop(action) : null,
    );

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (tools) ...[
          const GnMenuSection('Herramientas'),
          item(
            .stickers,
            'gn-tool-sticker',
            Symbols.sticker_rounded,
            'Pegatinas',
            enabled: !readOnly,
          ),
          item(
            .laser,
            'gn-tool-laser',
            Symbols.stylus_laser_pointer_rounded,
            'Puntero láser',
            trailing: laserInUse ? 'En uso' : null,
          ),
          if (fingerDrawing case final fingerDrawing?)
            SwitchListTile(
              key: const Key('gn-finger-drawing'),
              dense: true,
              secondary: const Icon(Symbols.touch_app_rounded),
              title: const Text(
                'Dibujar con el dedo',
                style: TextStyle(fontSize: 15),
              ),
              value: fingerDrawing,
              onChanged: readOnly
                  ? null
                  : (_) =>
                        Navigator.of(context).pop(GnPageAction.fingerDrawing),
            ),
          const Divider(height: 8),
        ],
        // under the tools it is one group more, not the name of the menu
        if (tools)
          GnMenuSection('Página ${pageIndex + 1}')
        else
          GnMenuTitle('Página ${pageIndex + 1}'),
        if (!readOnly) ...[
          item(
            .bookmark,
            'gn-page-bookmark',
            bookmarked
                ? Symbols.bookmark_remove_rounded
                : Symbols.bookmark_add_rounded,
            bookmarked ? 'Quitar de marcadores' : 'Añadir a marcadores',
          ),
          item(
            .outline,
            'gn-page-outline',
            Symbols.format_list_bulleted_add_rounded,
            inOutline ? 'Editar en el esquema' : 'Añadir al esquema',
          ),
          item(
            .duplicate,
            'gn-page-duplicate',
            Symbols.content_copy_rounded,
            'Duplicar página',
          ),
          item(
            .template,
            'gn-change-template',
            Symbols.dashboard_customize_rounded,
            'Cambiar plantilla',
          ),
          if (hasBackgroundImage)
            item(
              .background,
              'gn-page-background',
              Symbols.wallpaper_rounded,
              'Ajustar la imagen de fondo',
            ),
        ],
        item(
          .goTo,
          'gn-page-goto',
          Symbols.shortcut_rounded,
          'Ir a la página',
          trailing: '${pageIndex + 1} de $pageCount',
        ),
        if (!readOnly) ...[
          const Divider(height: 8),
          const GnMenuSection('Borrar o eliminar'),
          item(
            .deleteItems,
            'gn-page-delete-items',
            Symbols.checklist_rounded,
            'Eliminar elementos específicos',
            enabled: hasContent,
          ),
          item(
            .clear,
            'gn-page-clear',
            Symbols.cleaning_services_rounded,
            'Borrar el contenido',
            enabled: hasContent,
            destructive: true,
          ),
          item(
            .delete,
            'gn-page-delete',
            Symbols.delete_rounded,
            'Eliminar página',
            enabled: canDelete,
            destructive: true,
          ),
          item(
            .clearAll,
            'gn-page-clear-all',
            Symbols.delete_sweep_rounded,
            'Borrar todas las páginas',
            enabled: !documentIsEmpty,
            destructive: true,
          ),
        ],
        if (watching case final watching?) ...[
          const Divider(height: 8),
          SwitchListTile(
            key: const Key('gn-page-watch'),
            dense: true,
            title: const Text('Seguir los cambios del servidor'),
            subtitle: const Text('La nota queda de solo lectura'),
            value: watching,
            onChanged: (_) =>
                Navigator.of(context).pop(GnPageAction.watchServer),
          ),
        ],
      ],
    );
  }
}
