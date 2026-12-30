import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_tab_bar.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/goodnotes/gn_tool_layer.dart';
import 'package:saber/components/goodnotes/gn_tool_strip.dart';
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

/// The top of the editor: the open documents, then the tools. The options of
/// the chosen tool sit beside them, or in a row below on narrow screens, so
/// nothing floats over the page.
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
    required this.onShare,
    this.shareKey,
    required this.panels,
    required this.onPaste,
    required this.onTextOptions,
    required this.width,
    this.showTitleRow = true,
  });

  /// Which parts of the toolbar are open.
  final GnPanels panels;

  /// Pastes what was cut or copied with the lasso.
  final VoidCallback onPaste, onTextOptions;

  /// The width of the screen, which decides where things fit.
  final double width;

  /// From this width the options fit in the same row as the tools.
  static const inlineOptionsWidth = 1360.0;

  /// Below this width undo and redo float over the page instead.
  static const historyButtonsWidth = 600.0;

  /// The editor's tool state and callbacks.
  final Toolbar actions;

  /// The first row: home button and document name.
  final Widget tabs;

  final VoidCallback onShowPages, onStickers, onShare;
  final VoidCallback onToggleOptions;

  /// Given the context of the button, to hang the menu from it.
  final ValueChanged<BuildContext> onAddPage, onMore;

  /// Lets the share menu be opened from the keyboard too.
  final Key? shareKey;
  final bool showTitleRow;

  static const _titleHeight = GnTabBar.height,
      _toolHeight = 62.0,
      _optionsHeight = 56.0;

  bool get _inline => width >= inlineOptionsWidth;

  bool get _optionsRow => !_inline && panels.options && !actions.readOnly;

  /// The last writing tool used, to go back to it from another tool.
  static Pen? _lastInk;

  @override
  Size get preferredSize => Size.fromHeight(
    (showTitleRow ? _titleHeight : 0) +
        _toolHeight +
        (_optionsRow ? _optionsHeight : 0),
  );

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
        ink: .violet,
        label: 'Lazo',
        tooltip: t.editor.toolbar.select,
        selected: current is Select,
        onPressed: canEdit
            ? () => _pick(current is Select, () => Select.currentSelect)
            : null,
        icon: const Icon(Symbols.lasso_select_rounded),
      ),
      GnButton(
        key: const Key('gn-tool-pen'),
        ink: .blue,
        // its kinds (pen, ballpoint...) are named in the strip
        label: 'Escribir',
        tooltip: t.editor.pens.ballpointPen,
        selected: isInk,
        onPressed: canEdit
            ? () => _pick(isInk, () => _lastInk ?? _inkPen())
            : null,
        mark: (_lastInk ?? _inkPen()).color,
        icon: Icon(gnPenIcon(_lastInk ?? _inkPen())),
      ),
      GnButton(
        key: const Key('gn-tool-eraser'),
        ink: .pink,
        label: 'Goma',
        tooltip: t.editor.toolbar.toggleEraser,
        selected: current is Eraser,
        onPressed: canEdit ? () => _pick(current is Eraser, Eraser.new) : null,
        icon: const Icon(Symbols.ink_eraser_rounded),
      ),
      GnButton(
        key: const Key('gn-tool-text'),
        ink: .blue,
        label: 'Texto',
        tooltip: t.editor.toolbar.text,
        selected: actions.textEditing,
        onPressed: canEdit ? actions.toggleTextEditing : null,
        icon: const Icon(Symbols.title_rounded),
      ),
      GnButton(
        key: const Key('gn-tool-sticker'),
        ink: .amber,
        label: 'Pegatina',
        tooltip: 'Pegatinas',
        onPressed: canEdit ? onStickers : null,
        icon: const Icon(Symbols.sticker_rounded),
      ),
      GnButton(
        key: const Key('gn-tool-image'),
        ink: .teal,
        label: 'Imagen',
        tooltip: t.editor.toolbar.photo,
        onPressed: canEdit ? actions.pickPhoto : null,
        icon: const Icon(Symbols.image_rounded),
      ),
      GnButton(
        key: const Key('gn-tool-shapes'),
        ink: .orange,
        label: 'Figura',
        tooltip: t.editor.pens.shapePen,
        selected: isShape,
        onPressed: canEdit ? () => _pick(isShape, GnShapeTool.new) : null,
        icon: const Icon(Symbols.shapes_rounded),
      ),
      GnButton(
        key: const Key('gn-tool-laser'),
        ink: .red,
        label: 'Láser',
        tooltip: t.editor.pens.laserPointer,
        selected: current is LaserPointer,
        // works even in read-only mode
        onPressed: () => _pick(
          current is LaserPointer,
          () => LaserPointer.currentLaserPointer,
        ),
        icon: const Icon(Symbols.stylus_laser_pointer_rounded),
      ),
    ];

    final colors = ColorScheme.of(context);
    final history = width >= historyButtonsWidth;
    // phones: the buttons at the sides are just their icon
    final compact = !history;
    final sideWidth = compact ? 38.0 : 46.0;
    final left = [
      GnButton(
        key: const Key('gn-pages'),
        ink: .violet,
        label: compact ? null : 'Páginas',
        width: sideWidth,
        tooltip: t.editor.pages,
        selected: panels.pages,
        onPressed: onShowPages,
        icon: const Icon(Symbols.view_sidebar_rounded),
      ),
      if (!stows.hideFingerDrawingToggle.value)
        ValueListenableBuilder(
          valueListenable: stows.editorFingerDrawing,
          builder: (context, fingerDrawing, _) => GnButton(
            ink: .teal,
            label: compact ? null : 'Dedo',
            width: sideWidth,
            tooltip: t.editor.toolbar.toggleFingerDrawing,
            selected: fingerDrawing,
            onPressed: canEdit ? actions.toggleFingerDrawing : null,
            icon: const Icon(Symbols.touch_app_rounded),
          ),
        ),
      if (history) ...[
        const GnDivider(),
        GnButton(
          ink: .slate,
          label: 'Deshacer',
          tooltip: t.editor.toolbar.undo,
          onPressed: canEdit && actions.isUndoPossible ? actions.undo : null,
          icon: const Icon(Symbols.undo_rounded),
        ),
        GnButton(
          ink: .slate,
          label: 'Rehacer',
          tooltip: t.editor.toolbar.redo,
          onPressed: canEdit && actions.isRedoPossible ? actions.redo : null,
          icon: const Icon(Symbols.redo_rounded),
        ),
      ],
    ];
    final right = [
      Builder(
        builder: (context) => GnButton(
          key: const Key('gn-add-page'),
          ink: .green,
          label: compact ? null : 'Añadir',
          width: sideWidth,
          tooltip: t.editor.menu.insertPage,
          onPressed: canEdit ? () => onAddPage(context) : null,
          icon: const Icon(Symbols.note_add_rounded),
        ),
      ),
      KeyedSubtree(
        key: shareKey,
        child: GnButton(
          key: const Key('gn-share'),
          ink: .orange,
          label: compact ? null : 'Exportar',
          width: sideWidth,
          tooltip: t.editor.toolbar.export,
          onPressed: canEdit ? onShare : null,
          icon: const Icon(Symbols.ios_share_rounded),
        ),
      ),
      Builder(
        builder: (context) => GnButton(
          key: const Key('gn-more'),
          ink: .slate,
          label: compact ? null : 'Más',
          width: sideWidth,
          tooltip: MaterialLocalizations.of(context).showMenuTooltip,
          onPressed: () => onMore(context),
          icon: const Icon(Symbols.more_horiz_rounded),
        ),
      ),
      if (DynamicMaterialApp.isFullscreen)
        GnButton(
          ink: .slate,
          label: compact ? null : 'Salir',
          width: sideWidth,
          tooltip: t.editor.toolbar.fullscreen,
          onPressed: () =>
              DynamicMaterialApp.setFullscreen(false, updateSystem: true),
          icon: const Icon(Symbols.fullscreen_exit_rounded),
        ),
    ];

    // the strip also changes on its own, without the editor being rebuilt
    Widget strip() => ListenableBuilder(
      listenable: panels,
      builder: (context, _) => !panels.options
          ? const SizedBox.shrink()
          : GnToolStrip(
              actions: actions,
              onToggleSizeSlider: panels.toggleSizeSlider,
              onChanged: panels.changed,
              onPaste: onPaste,
              onTextOptions: onTextOptions,
            ),
    );

    Widget scrolling(List<Widget> children) => SingleChildScrollView(
      scrollDirection: .horizontal,
      child: Row(spacing: 4, children: children),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // status bar icons that show over the bar
      value: colors.brightness == .light
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: Material(
        color: showTitleRow ? colors.surfaceContainerHigh : colors.surface,
        child: SafeArea(
          bottom: false,
          child: Column(
            mainAxisSize: .min,
            children: [
              if (showTitleRow) SizedBox(height: _titleHeight, child: tabs),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(
                    bottom: BorderSide(color: colors.outlineVariant),
                  ),
                ),
                child: Column(
                  mainAxisSize: .min,
                  children: [
                    SizedBox(
                      // the hairline is inside the preferred size
                      height: _toolHeight - (_optionsRow ? 0 : 1),
                      child: Padding(
                        padding: const .symmetric(horizontal: 6),
                        child: Row(
                          spacing: 4,
                          children: [
                            ...left,
                            if (_inline) ...[
                              // the tools never move when the options change
                              const GnDivider(),
                              ...tools,
                              const GnDivider(),
                              Expanded(child: strip()),
                            ] else
                              Expanded(child: Center(child: scrolling(tools))),
                            ...right,
                          ],
                        ),
                      ),
                    ),
                    if (_optionsRow)
                      SizedBox(
                        height: _optionsHeight - 1,
                        child: Center(child: strip()),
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
