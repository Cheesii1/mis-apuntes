import 'package:flutter/services.dart';
import 'package:keybinder/keybinder.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_pages_panel.dart';
import 'package:saber/components/goodnotes/gn_selection_menu.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/goodnotes/gn_top_bar.dart';
import 'package:saber/components/theming/dynamic_material_app.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/i18n/strings.g.dart';

/// Which floating panels of the editor are open.
class GnPanels extends ChangeNotifier {
  var options = true, sizeSlider = false, pages = false;

  /// Which list the panel of pages shows.
  var pagesTab = GnPagesTab.pages;

  void toggleOptions() => _change(() => options = !options);
  void toggleSizeSlider() => _change(() => sizeSlider = !sizeSlider);
  void togglePages() => _change(() => pages = !pages);
  void changed() => notifyListeners();

  void _change(VoidCallback change) {
    change();
    notifyListeners();
  }
}

/// The canvas, with what floats over it: the size slider, the menu of the
/// selection and, on narrow screens, undo and redo.
class GnToolLayer extends StatefulWidget {
  const new({
    super.key,
    required this.actions,
    required this.panels,
    required this.child,
    required this.selection,
    required this.pageMoved,
    required this.onShare,
    required this.pagesPanel,
    required this.onClosePages,
  });

  final Toolbar actions;
  final GnPanels panels;
  final Widget child;
  final GnSelectionActions selection;
  final Listenable pageMoved;
  final VoidCallback onShare;

  /// The panel that slides out from the left side.
  final WidgetBuilder pagesPanel;
  final VoidCallback onClosePages;

  /// From this width the document can still be used beside the panel.
  static const besideWidth = 700.0;

  @override
  State<GnToolLayer> createState() => _GnToolLayerState();
}

class _GnToolLayerState extends State<GnToolLayer> {
  Toolbar get actions => widget.actions;
  GnPanels get panels => widget.panels;

  final _keybindings = <Keybinding>[];

  void _bind(List<KeyCode> keys, VoidCallback action) {
    final keybinding = Keybinding(keys, inclusive: true);
    _keybindings.add(keybinding);
    Keybinder.bind(keybinding, action);
  }

  @override
  void initState() {
    super.initState();
    KeyCode key(LogicalKeyboardKey key) => KeyCode.from(key);
    _bind([KeyCode.ctrl, key(.keyF)], () => actions.toggleFingerDrawing());
    _bind([KeyCode.ctrl, key(.keyE)], () => actions.setTool(Eraser()));
    _bind([KeyCode.ctrl, KeyCode.shift, key(.keyS)], () => widget.onShare());
    _bind([key(.f11)], () {
      DynamicMaterialApp.setFullscreen(
        !DynamicMaterialApp.isFullscreen,
        updateSystem: true,
      );
    });
    _bind([KeyCode.ctrl, key(.keyV)], () => actions.paste());
    DynamicMaterialApp.addFullscreenListener(_rebuild);
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    DynamicMaterialApp.removeFullscreenListener(_rebuild);
    if (DynamicMaterialApp.isFullscreen) {
      DynamicMaterialApp.setFullscreen(false, updateSystem: true);
    }
    _keybindings.forEach(Keybinder.remove);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tool = actions.currentTool;
    if (tool is Select) panels.options = true;
    // on wide screens undo and redo are in the top bar
    final floatingHistory =
        MediaQuery.sizeOf(context).width < GnTopBar.historyButtonsWidth;

    return ListenableBuilder(
      listenable: panels,
      builder: (context, _) => Stack(
        children: [
          Positioned.fill(child: widget.child),
          if (tool is Select)
            Positioned.fill(
              child: GnSelectionOverlay(
                actions: widget.selection,
                repaint: widget.pageMoved,
              ),
            ),
          if (floatingHistory)
            Positioned(left: 8, bottom: 8, child: _undoPill()),
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Align(
              alignment: .topCenter,
              child: Column(
                mainAxisSize: .min,
                spacing: 6,
                children: _topPanels(tool),
              ),
            ),
          ),
          // on narrow screens, touching outside the panel puts it away
          if (panels.pages &&
              MediaQuery.sizeOf(context).width < GnToolLayer.besideWidth)
            Positioned.fill(
              child: GestureDetector(
                key: const Key('gn-pages-scrim'),
                onTap: widget.onClosePages,
                child: const ColoredBox(color: Colors.black26),
              ),
            ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => SlideTransition(
                position: animation.drive(
                  Tween(begin: const Offset(-1, 0), end: Offset.zero),
                ),
                child: child,
              ),
              layoutBuilder: (current, previous) => Stack(
                alignment: .centerLeft,
                children: [...previous, ?current],
              ),
              child: panels.pages
                  // the back button closes the panel before the document
                  ? PopScope(
                      canPop: false,
                      onPopInvokedWithResult: (didPop, _) {
                        if (!didPop) widget.onClosePages();
                      },
                      child: widget.pagesPanel(context),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _topPanels(Object tool) {
    if (!panels.options || actions.textEditing) return const [];

    return [
      if (panels.sizeSlider && tool is Pen)
        GnPill(
          child: SizePicker(
            key: ValueKey(tool.options),
            axis: .horizontal,
            pen: tool,
          ),
        ),
    ];
  }

  Widget _undoPill() => GnPill(
    child: Row(
      mainAxisSize: .min,
      children: [
        GnButton(
          ink: .slate,
          label: 'Deshacer',
          width: 54,
          tooltip: t.editor.toolbar.undo,
          onPressed: !actions.readOnly && actions.isUndoPossible
              ? actions.undo
              : null,
          icon: const Icon(Symbols.undo_rounded),
        ),
        const SizedBox(width: 6),
        GnButton(
          ink: .slate,
          label: 'Rehacer',
          width: 54,
          tooltip: t.editor.toolbar.redo,
          onPressed: !actions.readOnly && actions.isRedoPossible
              ? actions.redo
              : null,
          icon: const Icon(Symbols.redo_rounded),
        ),
      ],
    ),
  );
}
