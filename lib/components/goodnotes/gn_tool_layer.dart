import 'package:flutter/services.dart';
import 'package:keybinder/keybinder.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_selection_menu.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/goodnotes/gn_tool_strip.dart';
import 'package:saber/components/theming/dynamic_material_app.dart';
import 'package:saber/components/toolbar/color_bar.dart';
import 'package:saber/components/toolbar/export_bar.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/i18n/strings.g.dart';

/// Which floating panels of the editor are open.
class GnPanels extends ChangeNotifier {
  var options = true, colors = false, sizeSlider = false, export = false;

  void toggleOptions() => _change(() => options = !options);
  void toggleColors() => _change(() => colors = !colors);
  void toggleSizeSlider() => _change(() => sizeSlider = !sizeSlider);
  void toggleExport() => _change(() => export = !export);
  void changed() => notifyListeners();

  void _change(VoidCallback change) {
    change();
    notifyListeners();
  }
}

/// The canvas with the floating tool options, undo/redo and export panels.
class GnToolLayer extends StatefulWidget {
  const new({
    super.key,
    required this.actions,
    required this.panels,
    required this.invert,
    required this.child,
    required this.selection,
    required this.pageMoved,
  });

  final Toolbar actions;
  final GnPanels panels;
  final bool invert;
  final Widget child;
  final GnSelectionActions selection;
  final Listenable pageMoved;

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
    _bind([KeyCode.ctrl, key(.keyC)], () => panels.toggleColors());
    _bind([KeyCode.ctrl, KeyCode.shift, key(.keyS)], () {
      panels.toggleExport();
    });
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

    return ListenableBuilder(
      listenable: panels,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          return Stack(
            children: [
              Positioned.fill(child: widget.child),
              if (tool is Select)
                Positioned.fill(
                  child: GnSelectionOverlay(
                    actions: widget.selection,
                    repaint: widget.pageMoved,
                  ),
                ),
              Positioned(
                left: wide ? 56 : 8,
                top: wide ? 8 : null,
                bottom: wide ? null : 8,
                child: _undoPill(),
              ),
              Positioned(
                top: 8,
                left: wide ? 170 : 8,
                right: wide ? 170 : 8,
                child: Align(
                  alignment: .topCenter,
                  child: Column(
                    mainAxisSize: .min,
                    spacing: 6,
                    children: _topPanels(tool),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _topPanels(Object tool) {
    if (panels.export) {
      return [
        GnPill(
          child: ExportBar(
            axis: .horizontal,
            toggleExportBar: panels.toggleExport,
            exportAsSba: actions.exportAsSba,
            exportAsPdf: actions.exportAsPdf,
            exportAsPng: actions.exportAsPng,
          ),
        ),
      ];
    }
    if (!panels.options || actions.textEditing) return const [];

    return [
      GnToolStrip(
        actions: actions,
        onToggleSizeSlider: panels.toggleSizeSlider,
        onChanged: panels.changed,
        onPaste: widget.selection.pasteSelection,
      ),
      if (panels.colors && tool is Pen)
        GnPill(
          child: ColorBar(
            axis: .horizontal,
            setColor: actions.setColor,
            currentColor: tool.color,
            invert: widget.invert,
          ),
        ),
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
        IconButton(
          tooltip: t.editor.toolbar.undo,
          onPressed: !actions.readOnly && actions.isUndoPossible
              ? actions.undo
              : null,
          icon: const Icon(Icons.undo),
        ),
        IconButton(
          tooltip: t.editor.toolbar.redo,
          onPressed: !actions.readOnly && actions.isRedoPossible
              ? actions.redo
              : null,
          icon: const Icon(Icons.redo),
        ),
      ],
    ),
  );
}
