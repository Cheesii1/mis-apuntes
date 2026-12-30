import 'dart:math';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_color_popup.dart';
import 'package:saber/components/goodnotes/gn_pen_popup.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/goodnotes/line_style.dart';
import 'package:saber/data/goodnotes/pen_sizes.dart';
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

/// The icon of each kind of pen, the same everywhere in the editor.
IconData gnPenIcon(Pen pen) => switch (pen) {
  Highlighter() => Symbols.stylus_highlighter_rounded,
  Pencil() => Symbols.stylus_pencil_rounded,
  _ when pen.icon == Pen.ballpointPenIcon => Symbols.stylus_pen_rounded,
  _ => Symbols.stylus_fountain_pen_rounded,
};

/// The options of the selected tool: next to the tools, or in a row of their
/// own when the screen is too narrow for both.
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

  static const _divider = GnDivider();

  ColorScheme get _colors => ColorScheme.of(context);

  /// Tinted when it is the chosen one, like the tools.
  ButtonStyle _style(bool selected) => IconButton.styleFrom(
    foregroundColor: selected ? _colors.primary : _colors.onSurface,
    backgroundColor: selected ? _colors.primaryContainer : Colors.transparent,
    shape: const RoundedRectangleBorder(borderRadius: .all(.circular(10))),
    padding: .zero,
    minimumSize: const Size(36, 40),
    fixedSize: const Size(36, 40),
    maximumSize: const Size(36, 40),
    tapTargetSize: .shrinkWrap,
    visualDensity: VisualDensity.standard,
  );

  Widget _penType({
    required String name,
    required String tooltip,
    required IconData icon,
    required bool selected,
    required Pen Function() pen,
  }) => IconButton(
    key: Key('gn-pen-$name'),
    tooltip: tooltip,
    isSelected: selected,
    onPressed: () => selected ? _openPenSettings() : actions.setTool(pen()),
    icon: Icon(icon, size: 22, fill: selected ? 1 : 0),
    style: _style(selected),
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

  /// Tapping the thickness in use again shows the slider that changes it.
  void _pickSize(Pen pen, int index) {
    // read now: the slider may have changed it since the last build
    final inUse =
        GnPenSizes.selected(pen) == index &&
        GnPenSizes.of(pen)[index] == pen.options.size;
    _changed(() => GnPenSizes.select(pen, index));
    if (inUse) widget.onToggleSizeSlider();
  }

  List<Widget> _penOptions(Pen pen) {
    final highlighter = pen is Highlighter;
    final sizes = GnPenSizes.of(pen);
    final sizeInUse = GnPenSizes.selected(pen);
    final colors = _slots(highlighter);
    final argb = pen.color.withValues(alpha: 1).toARGB32();

    return [
      if (pen is ShapePen || pen is GnShapeTool)
        ..._shapeButtons(pen)
      else ...[
        _penType(
          name: 'fountain',
          tooltip: t.editor.pens.fountainPen,
          icon: Symbols.stylus_fountain_pen_rounded,
          selected: pen.icon == Pen.fountainPenIcon,
          pen: Pen.fountainPen,
        ),
        _penType(
          name: 'ballpoint',
          tooltip: t.editor.pens.ballpointPen,
          icon: Symbols.stylus_pen_rounded,
          selected: pen.icon == Pen.ballpointPenIcon,
          pen: Pen.ballpointPen,
        ),
        _penType(
          name: 'pencil',
          tooltip: t.editor.pens.pencil,
          icon: Symbols.stylus_pencil_rounded,
          selected: pen is Pencil,
          pen: () => Pencil.currentPencil,
        ),
        _penType(
          name: 'highlighter',
          tooltip: t.editor.pens.highlighter,
          icon: Symbols.stylus_highlighter_rounded,
          selected: highlighter,
          pen: () => Highlighter.currentHighlighter,
        ),
      ],
      _divider,
      for (final (index, size) in sizes.indexed)
        IconButton(
          key: Key('gn-size-$index'),
          tooltip: '${t.editor.penOptions.size} ${size.round()}',
          isSelected: index == sizeInUse,
          onPressed: () => _pickSize(pen, index),
          style: _style(index == sizeInUse),
          icon: Container(
            width: 20,
            height: 2.0 + index * 2,
            decoration: BoxDecoration(
              color: index == sizeInUse ? _colors.primary : _colors.onSurface,
              borderRadius: const .all(.circular(4)),
            ),
          ),
        ),
      if (!highlighter) _lineStyleButton(pen),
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

  /// Whole, dashed or dotted.
  Widget _lineStyleButton(Pen pen) {
    final current = GnPenSizes.lineStyle(pen);
    return PopupMenuButton<GnLineStyle>(
      key: const Key('gn-line-style'),
      tooltip: 'Tipo de línea: ${current.label}',
      initialValue: current,
      onSelected: (style) =>
          _changed(() => GnPenSizes.setLineStyle(pen, style)),
      itemBuilder: (context) => [
        for (final style in GnLineStyle.values)
          PopupMenuItem(
            key: Key('gn-line-${style.name}'),
            value: style,
            child: Row(
              spacing: 12,
              children: [GnLineIcon(style), Text(style.label)],
            ),
          ),
      ],
      child: Padding(
        padding: const .symmetric(horizontal: 6, vertical: 12),
        child: Row(
          mainAxisSize: .min,
          children: [
            GnLineIcon(current),
            const Icon(Symbols.keyboard_arrow_down_rounded, size: 16),
          ],
        ),
      ),
    );
  }

  /// Drawn in the color of the button, like the other icons.
  static Widget _outline({double radius = 1, double side = 15}) => Builder(
    builder: (context) => Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        border: Border.all(color: IconTheme.of(context).color!, width: 1.6),
        borderRadius: .circular(radius),
      ),
    ),
  );

  static Widget _shapeIcon(GnShape shape) => switch (shape) {
    .square => _outline(),
    .circle => const Icon(Symbols.circle_rounded, size: 20),
    .triangle => const Icon(Symbols.change_history_rounded, size: 20),
    .diamond => Transform.rotate(angle: pi / 4, child: _outline(side: 13)),
    .rounded => _outline(radius: 6),
    .arrow => const Icon(Symbols.north_east_rounded, size: 20),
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
      style: _style(selected).copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(32, 40)),
        fixedSize: const WidgetStatePropertyAll(Size(32, 40)),
        maximumSize: const WidgetStatePropertyAll(Size(32, 40)),
      ),
    );

    return [
      button(
        name: 'auto',
        tooltip: t.editor.pens.shapePen,
        icon: const Icon(Symbols.gesture_rounded, size: 20),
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
              Text(partial ? 'Estándar' : 'De trazos'),
              const Icon(Symbols.keyboard_arrow_down_rounded, size: 18),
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
              color: stows.eraserSize.value == size
                  ? _colors.primaryContainer
                  : Colors.transparent,
              border: Border.all(
                color: stows.eraserSize.value == size
                    ? _colors.primary
                    : _colors.outline,
                width: 1.6,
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
        foregroundColor: rect == value ? _colors.primary : _colors.onSurface,
        backgroundColor: rect == value ? _colors.primaryContainer : null,
        shape: const RoundedRectangleBorder(borderRadius: .all(.circular(10))),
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
        icon: Symbols.gesture_rounded,
        value: false,
      ),
      type(
        name: 'rect',
        label: 'Rectangular',
        icon: Symbols.crop_square_rounded,
        value: true,
      ),
      _divider,
      PopupMenuButton<String>(
        key: const Key('gn-lasso-include'),
        tooltip: 'Qué incluir en la selección',
        icon: const Icon(Symbols.filter_list_rounded),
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
          icon: const Icon(Symbols.content_paste_rounded),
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

    return SingleChildScrollView(
      scrollDirection: .horizontal,
      child: Row(mainAxisSize: .min, children: children),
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
    final colors = ColorScheme.of(context);
    return InkResponse(
      onTap: onTap,
      radius: 20,
      // the chosen color gets a ring around it, with a gap
      child: Container(
        width: 30,
        height: 30,
        margin: const .symmetric(horizontal: 2, vertical: 5),
        padding: const .all(2.5),
        decoration: BoxDecoration(
          shape: .circle,
          border: Border.all(
            color: selected ? colors.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: .circle,
            color: color,
            border: Border.all(color: colors.onSurface.withValues(alpha: 0.18)),
          ),
          // the selected color can be changed: the arrow opens the palette
          child: selected
              ? Icon(
                  Symbols.keyboard_arrow_down_rounded,
                  size: 17,
                  weight: 600,
                  color: color.computeLuminance() > 0.5
                      ? Colors.black
                      : Colors.white,
                )
              : null,
        ),
      ),
    );
  }
}
