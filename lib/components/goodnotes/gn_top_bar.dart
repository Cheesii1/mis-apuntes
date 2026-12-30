import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_chrome.dart';
import 'package:saber/components/goodnotes/gn_pen_icon.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/goodnotes/gn_tab_bar.dart';
import 'package:saber/components/goodnotes/gn_tool_layer.dart';
import 'package:saber/components/goodnotes/gn_tool_strip.dart';
import 'package:saber/components/theming/dynamic_material_app.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/goodnotes/shape_tool.dart';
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

  final VoidCallback onShowPages, onShare;
  final VoidCallback onToggleOptions;

  /// Given the context of the button, to hang the menu from it.
  final ValueChanged<BuildContext> onAddPage, onMore;

  /// Lets the share menu be opened from the keyboard too.
  final Key? shareKey;
  final bool showTitleRow;

  static const _titleHeight = GnTabBar.height,
      _toolHeight = 56.0,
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
  Widget build(BuildContext context) => GnBar(child: Builder(builder: _bar));

  Widget _bar(BuildContext context) {
    final current = actions.currentTool;
    final isShape = current is ShapePen || current is GnShapeTool;
    if (current is Pen && !isShape) _lastInk = current;
    final isInk = current is Pen && !isShape;
    final canEdit = !actions.readOnly;

    final history = width >= historyButtonsWidth;
    // phones: narrower buttons, so that they all fit
    final sideWidth = history ? 44.0 : 38.0;
    final penInUse = _lastInk ?? _inkPen();
    final tools = [
      GnButton(
        width: sideWidth,
        key: const Key('gn-tool-lasso'),
        tooltip: t.editor.toolbar.select,
        selected: current is Select,
        onPressed: canEdit
            ? () => _pick(current is Select, () => Select.currentSelect)
            : null,
        icon: const Icon(Symbols.lasso_select_rounded),
      ),
      GnButton(
        width: sideWidth,
        key: const Key('gn-tool-pen'),
        // shows the kind in use; the others are in the strip
        tooltip: 'Escribir',
        selected: isInk,
        onPressed: canEdit
            ? () => _pick(isInk, () => _lastInk ?? _inkPen())
            : null,
        mark: penInUse.color,
        icon: GnPenIcon(gnPenKind(penInUse), size: 23),
      ),
      GnButton(
        width: sideWidth,
        key: const Key('gn-tool-eraser'),
        tooltip: t.editor.toolbar.toggleEraser,
        selected: current is Eraser,
        onPressed: canEdit ? () => _pick(current is Eraser, Eraser.new) : null,
        icon: const Icon(Symbols.ink_eraser_rounded),
      ),
      GnButton(
        width: sideWidth,
        key: const Key('gn-tool-text'),
        tooltip: t.editor.toolbar.text,
        selected: actions.textEditing,
        onPressed: canEdit ? actions.toggleTextEditing : null,
        icon: const Icon(Symbols.title_rounded),
      ),
      GnButton(
        width: sideWidth,
        key: const Key('gn-tool-image'),
        tooltip: t.editor.toolbar.photo,
        onPressed: canEdit ? actions.pickPhoto : null,
        icon: const Icon(Symbols.image_rounded),
      ),
      GnButton(
        width: sideWidth,
        key: const Key('gn-tool-shapes'),
        tooltip: t.editor.pens.shapePen,
        selected: isShape,
        onPressed: canEdit ? () => _pick(isShape, GnShapeTool.new) : null,
        icon: const Icon(Symbols.shapes_rounded),
      ),
      // lives in the "more" menu, and here only while it is in use
      if (current is LaserPointer)
        GnButton(
          width: sideWidth,
          key: const Key('gn-tool-laser'),
          tooltip: t.editor.pens.laserPointer,
          selected: true,
          // back to writing; works even in read-only mode
          onPressed: () => actions.setTool(_lastInk ?? _inkPen()),
          icon: const Icon(Symbols.stylus_laser_pointer_rounded),
        ),
    ];

    final colors = ColorScheme.of(context);
    final left = [
      GnButton(
        key: const Key('gn-pages'),
        width: sideWidth,
        tooltip: t.editor.pages,
        selected: panels.pages,
        onPressed: onShowPages,
        icon: const Icon(Symbols.view_sidebar_rounded),
      ),
      if (history) ...[
        const GnDivider(),
        GnButton(
          tooltip: t.editor.toolbar.undo,
          onPressed: canEdit && actions.isUndoPossible ? actions.undo : null,
          icon: const Icon(Symbols.undo_rounded),
        ),
        GnButton(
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
          width: sideWidth,
          tooltip: t.editor.toolbar.export,
          onPressed: canEdit ? onShare : null,
          icon: const Icon(Symbols.ios_share_rounded),
        ),
      ),
      Builder(
        builder: (context) => GnButton(
          key: const Key('gn-more'),
          width: sideWidth,
          tooltip: MaterialLocalizations.of(context).showMenuTooltip,
          onPressed: () => onMore(context),
          icon: const Icon(Symbols.more_horiz_rounded),
        ),
      ),
      if (DynamicMaterialApp.isFullscreen)
        GnButton(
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
          : GnDark(
              child: GnToolStrip(
                actions: actions,
                onToggleSizeSlider: panels.toggleSizeSlider,
                onChanged: panels.changed,
                onPaste: onPaste,
                onTextOptions: onTextOptions,
              ),
            ),
    );

    Widget scrolling(List<Widget> children) => SingleChildScrollView(
      scrollDirection: .horizontal,
      child: Row(spacing: history ? 6 : 0, children: children),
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
              ColoredBox(
                color: colors.surface,
                child: Column(
                  mainAxisSize: .min,
                  children: [
                    SizedBox(
                      height: _toolHeight,
                      child: Padding(
                        padding: const .symmetric(horizontal: 6),
                        child: Row(
                          // phones: every pixel is for the buttons
                          spacing: history ? 4 : 0,
                          children: [
                            ...left,
                            if (_inline) ...[
                              // the tools never move when the options change
                              const GnDivider(),
                              ...tools,
                              const GnDivider(),
                              Expanded(
                                child: Align(
                                  alignment: .centerLeft,
                                  child: strip(),
                                ),
                              ),
                            ] else
                              Expanded(child: Center(child: scrolling(tools))),
                            ...right,
                          ],
                        ),
                      ),
                    ),
                    if (_optionsRow)
                      SizedBox(
                        height: _optionsHeight,
                        child: Padding(
                          padding: const .fromLTRB(6, 2, 6, 6),
                          child: Center(child: strip()),
                        ),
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
