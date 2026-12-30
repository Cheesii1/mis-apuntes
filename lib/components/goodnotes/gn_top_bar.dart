import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/theming/dynamic_material_app.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/goodnotes/shape_tool.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/laser_pointer.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/data/tools/shape_pen.dart';
import 'package:saber/i18n/strings.g.dart';

/// The two blue rows at the top of the editor: the document, then the tools.
class GnTopBar extends StatelessWidget implements PreferredSizeWidget {
  const new({
    super.key,
    required this.actions,
    required this.tabs,
    required this.onShowPages,
    required this.onAddPage,
    required this.onStickers,
    required this.onMore,
    required this.onToggleOptions,
    required this.onToggleExport,
    this.showTitleRow = true,
  });

  /// The editor's tool state and callbacks.
  final Toolbar actions;

  /// The first row: home button and document name.
  final Widget tabs;

  final VoidCallback onShowPages, onAddPage, onStickers, onMore;
  final VoidCallback onToggleOptions, onToggleExport;
  final bool showTitleRow;

  static const _rowHeight = 48.0;

  /// The last writing tool used, to go back to it from another tool.
  static Pen? _lastInk;

  @override
  Size get preferredSize =>
      Size.fromHeight(showTitleRow ? _rowHeight * 2 : _rowHeight);

  static Pen _inkPen() =>
      Pen.currentPen is ShapePen ? Pen.fountainPen() : Pen.currentPen;

  /// Selects [tool], or shows/hides its options if it is already selected.
  void _pick(bool isSelected, Tool Function() tool) {
    if (isSelected) return onToggleOptions();
    if (actions.textEditing) actions.toggleTextEditing();
    actions.setTool(tool());
  }

  @override
  Widget build(BuildContext context) {
    final current = actions.currentTool;
    final isShape = current is ShapePen || current is GnShapeTool;
    if (current is Pen && !isShape) _lastInk = current;
    final isInk = current is Pen && !isShape;
    final canEdit = !actions.readOnly;

    final tools = [
      GnButton(
        key: const Key('gn-tool-lasso'),
        tooltip: t.editor.toolbar.select,
        selected: current is Select,
        onPressed: canEdit
            ? () => _pick(current is Select, () => Select.currentSelect)
            : null,
        icon: const Icon(CupertinoIcons.lasso),
      ),
      GnButton(
        key: const Key('gn-tool-pen'),
        tooltip: t.editor.pens.ballpointPen,
        selected: isInk,
        onPressed: canEdit
            ? () => _pick(isInk, () => _lastInk ?? _inkPen())
            : null,
        icon: const FaIcon(FontAwesomeIcons.pen, size: 18),
      ),
      GnButton(
        key: const Key('gn-tool-eraser'),
        tooltip: t.editor.toolbar.toggleEraser,
        selected: current is Eraser,
        onPressed: canEdit ? () => _pick(current is Eraser, Eraser.new) : null,
        icon: const FaIcon(FontAwesomeIcons.eraser, size: 18),
      ),
      GnButton(
        key: const Key('gn-tool-text'),
        tooltip: t.editor.toolbar.text,
        selected: actions.textEditing,
        onPressed: canEdit ? actions.toggleTextEditing : null,
        icon: const Icon(Icons.text_fields),
      ),
      GnButton(
        key: const Key('gn-tool-sticker'),
        tooltip: 'Pegatinas',
        onPressed: canEdit ? onStickers : null,
        icon: const Icon(Icons.emoji_emotions_outlined),
      ),
      GnButton(
        key: const Key('gn-tool-image'),
        tooltip: t.editor.toolbar.photo,
        onPressed: canEdit ? actions.pickPhoto : null,
        icon: const Icon(Icons.image_outlined),
      ),
      GnButton(
        key: const Key('gn-tool-shapes'),
        tooltip: t.editor.pens.shapePen,
        selected: isShape,
        onPressed: canEdit ? () => _pick(isShape, GnShapeTool.new) : null,
        icon: const Icon(Icons.category_outlined),
      ),
      GnButton(
        key: const Key('gn-tool-laser'),
        tooltip: t.editor.pens.laserPointer,
        selected: current is LaserPointer,
        // works even in read-only mode
        onPressed: () => _pick(
          current is LaserPointer,
          () => LaserPointer.currentLaserPointer,
        ),
        icon: const Icon(Symbols.stylus_laser_pointer),
      ),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // white status bar icons over the blue bar
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: GnColors.tabRow,
        child: SafeArea(
          bottom: false,
          child: Column(
            mainAxisSize: .min,
            children: [
              if (showTitleRow) SizedBox(height: _rowHeight, child: tabs),
              Container(
                height: _rowHeight,
                color: GnColors.toolRow,
                padding: const .symmetric(horizontal: 4),
                child: Row(
                  children: [
                    GnButton(
                      key: const Key('gn-pages'),
                      tooltip: t.editor.pages,
                      onPressed: onShowPages,
                      icon: const Icon(Icons.view_sidebar_outlined),
                    ),
                    if (!stows.hideFingerDrawingToggle.value)
                      ValueListenableBuilder(
                        valueListenable: stows.editorFingerDrawing,
                        builder: (context, fingerDrawing, _) => GnButton(
                          tooltip: t.editor.toolbar.toggleFingerDrawing,
                          selected: fingerDrawing,
                          onPressed: canEdit
                              ? actions.toggleFingerDrawing
                              : null,
                          icon: const Icon(CupertinoIcons.hand_draw),
                        ),
                      ),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          scrollDirection: .horizontal,
                          child: Row(spacing: 2, children: tools),
                        ),
                      ),
                    ),
                    GnButton(
                      key: const Key('gn-add-page'),
                      tooltip: t.editor.menu.insertPage,
                      onPressed: canEdit ? onAddPage : null,
                      icon: const Icon(Icons.note_add_outlined),
                    ),
                    GnButton(
                      tooltip: t.editor.toolbar.export,
                      onPressed: canEdit ? onToggleExport : null,
                      icon: const Icon(Icons.ios_share),
                    ),
                    GnButton(
                      key: const Key('gn-more'),
                      tooltip: MaterialLocalizations.of(context)
                          .showMenuTooltip,
                      onPressed: onMore,
                      icon: const Icon(Icons.more_horiz),
                    ),
                    if (DynamicMaterialApp.isFullscreen)
                      GnButton(
                        tooltip: t.editor.toolbar.fullscreen,
                        onPressed: () => DynamicMaterialApp.setFullscreen(
                          false,
                          updateSystem: true,
                        ),
                        icon: const Icon(Icons.fullscreen_exit),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
