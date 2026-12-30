import 'dart:math';

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_color_popup.dart';
import 'package:saber/components/goodnotes/gn_pen_popup.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/goodnotes/selection_ops.dart';
import 'package:saber/data/goodnotes/shape_tool.dart';
import 'package:saber/data/goodnotes/shapes.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/data/tools/shape_pen.dart';
import 'package:saber/i18n/strings.g.dart';

/// The options of the selected tool, floating under the tool row.
class GnToolStrip extends StatefulWidget {
  const new({
    super.key,
    required this.actions,
    required this.onToggleSizeSlider,
    required this.onChanged,
    required this.onPaste,
  });

  final Toolbar actions;
  final VoidCallback onToggleSizeSlider, onChanged, onPaste;

  static const _inkColors = [
    Colors.black,
    Colors.blue,
    Color(0xFF1E40FF),
    Colors.green,
    Colors.red,
    Colors.purple,
  ];
  static const _highlighterColors = [
    Colors.yellow,
    Colors.lightGreen,
    Colors.cyan,
    Colors.pink,
    Colors.orange,
    Colors.purple,
  ];
  static const eraserSizes = [10, 20, 40];

  @override
  State<GnToolStrip> createState() => _GnToolStripState();
}

class _GnToolStripState extends State<GnToolStrip> {
  Toolbar get actions => widget.actions;

  void _changed(VoidCallback change) {
    setState(change);
    widget.onChanged();
  }

  static const _divider = SizedBox(
    height: 24,
    child: VerticalDivider(width: 13, color: Colors.white24),
  );

  Widget _penType({
    required String name,
    required String tooltip,
    required Object? icon,
    required bool selected,
    required Pen Function() pen,
  }) => IconButton(
    key: Key('gn-pen-$name'),
    tooltip: tooltip,
    isSelected: selected,
    onPressed: () => selected ? _openPenSettings() : actions.setTool(pen()),
    icon: Row(
      mainAxisSize: .min,
      children: [
        FaIcon(icon! as FaIconData, size: 16),
        if (selected) const Icon(Icons.keyboard_arrow_down, size: 14),
      ],
    ),
    style: IconButton.styleFrom(
      backgroundColor: selected ? GnColors.accent.withValues(alpha: 0.5) : null,
      foregroundColor: Colors.white,
    ),
  );

  Future<void> _openPenSettings() async {
    final current = actions.currentTool;
    if (current is! Pen) return;
    final picked = await showGnPenPopup(context, pen: current);
    if (!mounted) return;
    if (picked != null) actions.setTool(picked);
    _changed(() {});
  }

  /// The colors of the dots: the user's own once changed.
  static List<Color> _slots(bool highlighter) {
    final saved = highlighter
        ? stows.gnHighlighterColors.value
        : stows.gnInkColors.value;
    final defaults = highlighter
        ? GnToolStrip._highlighterColors
        : GnToolStrip._inkColors;
    if (saved.length != defaults.length) return defaults;
    return [for (final argb in saved) Color(int.parse(argb))];
  }

  /// Opens the palette for the dot at [index] and keeps what is picked there.
  Future<void> _customizeColor(Pen pen, int index) async {
    final highlighter = pen is Highlighter;
    final colors = _slots(highlighter);
    final picked = await showGnColorPopup(
      context,
      title: highlighter ? 'Color del subrayador' : 'Color del bolígrafo',
      current: colors[index],
    );
    if (picked == null || !mounted) return;
    final stow = highlighter ? stows.gnHighlighterColors : stows.gnInkColors;
    stow.value = [
      for (final (i, color) in colors.indexed)
        '${(i == index ? picked : color).toARGB32()}',
    ];
    _changed(() => actions.setColor(picked));
  }

  List<Widget> _penOptions(Pen pen) {
    final highlighter = pen is Highlighter;
    final sizes = highlighter
        ? const [30.0, 50.0, 80.0]
        : const [2.0, 5.0, 10.0];
    final colors = _slots(highlighter);
    final argb = pen.color.withValues(alpha: 1).toARGB32();

    return [
      if (pen is ShapePen || pen is GnShapeTool)
        ..._shapeButtons(pen)
      else ...[
        _penType(
          name: 'fountain',
          tooltip: t.editor.pens.fountainPen,
          icon: Pen.fountainPenIcon,
          selected: pen.icon == Pen.fountainPenIcon,
          pen: Pen.fountainPen,
        ),
        _penType(
          name: 'ballpoint',
          tooltip: t.editor.pens.ballpointPen,
          icon: Pen.ballpointPenIcon,
          selected: pen.icon == Pen.ballpointPenIcon,
          pen: Pen.ballpointPen,
        ),
        _penType(
          name: 'pencil',
          tooltip: t.editor.pens.pencil,
          icon: Pencil.pencilIcon,
          selected: pen is Pencil,
          pen: () => Pencil.currentPencil,
        ),
        _penType(
          name: 'highlighter',
          tooltip: t.editor.pens.highlighter,
          icon: Highlighter.highlighterIcon,
          selected: highlighter,
          pen: () => Highlighter.currentHighlighter,
        ),
      ],
      _divider,
      for (final (index, size) in sizes.indexed)
        IconButton(
          key: Key('gn-size-$index'),
          tooltip: '${t.editor.penOptions.size} ${size.round()}',
          isSelected: pen.options.size == size,
          // tapping the selected thickness again shows the slider
          onPressed: () => pen.options.size == size
              ? widget.onToggleSizeSlider()
              : _changed(() {
                  pen.options.size = size;
                  pen.saveSettings();
                }),
          style: IconButton.styleFrom(
            backgroundColor: pen.options.size == size ? Colors.white12 : null,
          ),
          icon: Container(
            width: 20,
            height: 2.0 + index * 2,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: .all(.circular(4)),
            ),
          ),
        ),
      _divider,
      for (final (index, color) in colors.indexed)
        _ColorDot(
          key: Key('gn-color-$index'),
          color: color,
          // only one dot shows the arrow, even if two have the same color
          selected: index == colors.indexWhere((c) => c.toARGB32() == argb),
          onTap: () => argb == color.toARGB32()
              ? _customizeColor(pen, index)
              : actions.setColor(color),
        ),
    ];
  }

  static Widget _outline({double radius = 0, double side = 15}) => Container(
    width: side,
    height: side,
    decoration: BoxDecoration(
      border: Border.all(color: Colors.white, width: 2),
      borderRadius: .circular(radius),
    ),
  );

  static Widget _shapeIcon(GnShape shape) => switch (shape) {
    .square => _outline(),
    .circle => const Icon(Icons.circle_outlined, size: 20),
    .triangle => const Icon(Icons.change_history, size: 20),
    .diamond => Transform.rotate(angle: pi / 4, child: _outline(side: 13)),
    .rounded => _outline(radius: 6),
    .arrow => const Icon(Icons.north_east, size: 20),
  };

  /// "Draw it and it gets straightened", then the shapes made by dragging.
  List<Widget> _shapeButtons(Pen pen) {
    Widget button({
      required String name,
      required String tooltip,
      required Widget icon,
      required bool selected,
      required Pen Function() tool,
    }) => IconButton(
      key: Key('gn-shape-$name'),
      tooltip: tooltip,
      isSelected: selected,
      onPressed: () => _changed(() => actions.setTool(tool())),
      icon: icon,
      style: IconButton.styleFrom(
        backgroundColor: selected
            ? GnColors.accent.withValues(alpha: 0.5)
            : null,
        foregroundColor: Colors.white,
      ),
    );

    return [
      button(
        name: 'auto',
        tooltip: t.editor.pens.shapePen,
        icon: const Icon(Icons.gesture, size: 20),
        selected: pen is ShapePen,
        tool: ShapePen.new,
      ),
      for (final shape in GnShape.values)
        button(
          name: shape.name,
          tooltip: shape.label,
          icon: _shapeIcon(shape),
          selected: pen is GnShapeTool && GnShapeTool.shape == shape,
          tool: () {
            GnShapeTool.shape = shape;
            return GnShapeTool();
          },
        ),
    ];
  }

  List<Widget> _eraserOptions() {
    final partial = stows.eraserPartial.value;
    return [
      PopupMenuButton<bool>(
        key: const Key('gn-eraser-mode'),
        tooltip: t.editor.toolbar.toggleEraser,
        initialValue: partial,
        onSelected: (value) =>
            _changed(() => stows.eraserPartial.value = value),
        itemBuilder: (context) => const [
          PopupMenuItem(value: true, child: Text('Borrador estándar')),
          PopupMenuItem(value: false, child: Text('Borrador de trazos')),
        ],
        child: Padding(
          padding: const .all(8),
          child: Row(
            mainAxisSize: .min,
            children: [
              Text(
                partial ? 'Estándar' : 'De trazos',
                style: const TextStyle(color: Colors.white),
              ),
              const Icon(Icons.arrow_drop_down, color: Colors.white),
            ],
          ),
        ),
      ),
      _divider,
      for (final (index, size) in GnToolStrip.eraserSizes.indexed)
        IconButton(
          key: Key('gn-eraser-size-$index'),
          tooltip: '${t.editor.penOptions.size} $size',
          isSelected: stows.eraserSize.value == size,
          onPressed: () => _changed(() => stows.eraserSize.value = size),
          icon: Container(
            width: 14.0 + index * 7,
            height: 14.0 + index * 7,
            decoration: BoxDecoration(
              shape: .circle,
              color: Colors.white30,
              border: Border.all(
                color: stows.eraserSize.value == size
                    ? GnColors.accent
                    : Colors.white54,
                width: 2,
              ),
            ),
          ),
        ),
    ];
  }

  /// How the lasso selects, and what it catches. What can be done with
  /// the selection is in the menu that appears next to it.
  List<Widget> _selectOptions() {
    final rect = stows.gnLassoRect.value;
    Widget type({
      required String name,
      required String label,
      required IconData icon,
      required bool value,
    }) => TextButton.icon(
      key: Key('gn-lasso-$name'),
      onPressed: () => _changed(() => stows.gnLassoRect.value = value),
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: rect == value
            ? GnColors.accent.withValues(alpha: 0.5)
            : null,
      ),
    );
    final included = {
      'Escritura a mano': stows.gnLassoInk,
      'Imágenes y pegatinas': stows.gnLassoImages,
      'Formas': stows.gnLassoShapes,
    };

    return [
      type(
        name: 'freehand',
        label: 'Mano alzada',
        icon: Icons.gesture,
        value: false,
      ),
      type(
        name: 'rect',
        label: 'Rectangular',
        icon: Icons.crop_square,
        value: true,
      ),
      _divider,
      PopupMenuButton<String>(
        key: const Key('gn-lasso-include'),
        tooltip: 'Qué incluir en la selección',
        icon: const Icon(Icons.filter_list, color: Colors.white),
        onSelected: (name) =>
            _changed(() => included[name]!.value = !included[name]!.value),
        itemBuilder: (context) => [
          for (final MapEntry(key: name, value: stow) in included.entries)
            CheckedPopupMenuItem(
              value: name,
              checked: stow.value,
              child: Text(name),
            ),
        ],
      ),
      if (!GnClipboard.isEmpty)
        IconButton(
          key: const Key('gn-lasso-paste'),
          tooltip: 'Pegar',
          onPressed: widget.onPaste,
          icon: const Icon(Icons.content_paste, color: Colors.white),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final children = switch (actions.currentTool) {
      final Pen pen => _penOptions(pen),
      Eraser() => _eraserOptions(),
      Select() => _selectOptions(),
      _ => const <Widget>[],
    };
    if (children.isEmpty) return const SizedBox.shrink();

    return GnPill(
      child: SingleChildScrollView(
        scrollDirection: .horizontal,
        child: Row(mainAxisSize: .min, children: children),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const new({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 20,
      child: Container(
        width: 26,
        height: 26,
        margin: const .symmetric(horizontal: 4, vertical: 8),
        decoration: BoxDecoration(
          shape: .circle,
          color: color,
          border: Border.all(
            color: selected ? Colors.white : Colors.white24,
            width: selected ? 2 : 1,
          ),
        ),
        // the selected color can be changed: the arrow opens the palette
        child: selected
            ? Icon(
                Icons.keyboard_arrow_down,
                size: 18,
                color: color.computeLuminance() > 0.5
                    ? Colors.black
                    : Colors.white,
              )
            : null,
      ),
    );
  }
}
