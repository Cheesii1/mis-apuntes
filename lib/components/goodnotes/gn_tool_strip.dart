import 'dart:math';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_color_popup.dart';
import 'package:saber/components/goodnotes/gn_dropdown.dart';
import 'package:saber/components/goodnotes/gn_pen_icon.dart';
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
import 'package:stow/stow.dart';

/// The options of the selected tool: next to the tools, or in a row of their
/// own when the screen is too narrow for both.
class GnToolStrip extends StatefulWidget {
  const new({
    super.key,
    required this.actions,
    required this.onToggleSizeSlider,
    required this.onChanged,
    required this.onPaste,
    required this.onTextOptions,
  });

  final Toolbar actions;
  final VoidCallback onToggleSizeSlider, onChanged, onPaste;

  /// The size, color or way of typing changed.
  final VoidCallback onTextOptions;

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

  /// The kind of pen or shape in use is filled with the app's color. Sizes
  /// are only shaded, with [soft].
  ButtonStyle _style(
    bool selected, {
    bool soft = false,
    Size size = const Size(40, 40),
  }) => ButtonStyle(
    padding: const WidgetStatePropertyAll(EdgeInsets.zero),
    minimumSize: WidgetStatePropertyAll(size),
    fixedSize: WidgetStatePropertyAll(size),
    maximumSize: WidgetStatePropertyAll(size),
    tapTargetSize: .shrinkWrap,
    visualDensity: VisualDensity.standard,
    backgroundColor: soft && selected
        ? WidgetStatePropertyAll(_colors.surfaceContainerHighest)
        : null,
    foregroundColor: soft ? WidgetStatePropertyAll(_colors.onSurface) : null,
    iconColor: soft ? WidgetStatePropertyAll(_colors.onSurface) : null,
  );

  Widget _penType({
    required GnPenKind kind,
    required String tooltip,
    required bool selected,
    required Pen Function() pen,
  }) => IconButton(
    key: Key('gn-pen-${kind.name}'),
    tooltip: tooltip,
    isSelected: selected,
    onPressed: () => selected ? _openPenSettings() : actions.setTool(pen()),
    icon: GnPenIcon(kind, size: 26),
    style: _style(selected),
  );

  /// The face of a button that opens a menu: its icon and a small arrow.
  Widget _menuFace(Widget child) => SizedBox(
    height: 40,
    child: Padding(
      padding: const .symmetric(horizontal: 6),
      child: Row(
        mainAxisSize: .min,
        children: [
          child,
          const Icon(Symbols.keyboard_arrow_down_rounded, size: 16),
        ],
      ),
    ),
  );

  Future<void> _openPenSettings() async {
    final current = actions.currentTool;
    if (current is! Pen) return;
    await showGnPenPopup(context, pen: current);
    if (!mounted) return;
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
    if (saved.isEmpty) return defaults;
    return [for (final argb in saved) Color(int.parse(argb))];
  }

  static void _saveSlots(bool highlighter, List<Color> colors) {
    final stow = highlighter ? stows.gnHighlighterColors : stows.gnInkColors;
    stow.value = [for (final color in colors) '${color.toARGB32()}'];
  }

  /// Opens the palette for the dot at [index], to change its color or to take
  /// the dot away.
  Future<void> _customizeColor(Pen pen, int index) async {
    final highlighter = pen is Highlighter;
    final colors = [..._slots(highlighter)];
    final picked = await showGnColorPopup(
      context,
      title: highlighter ? 'Color del subrayador' : 'Color del bolígrafo',
      current: colors[index],
      onRemove: colors.length < 2
          ? null
          : () {
              colors.removeAt(index);
              _saveSlots(highlighter, colors);
              _changed(() => actions.setColor(colors[max(index - 1, 0)]));
            },
    );
    if (picked == null || !mounted) return;
    colors[index] = picked;
    _saveSlots(highlighter, colors);
    _changed(() => actions.setColor(picked));
  }

  /// One more dot, with a color of the user's choice.
  Future<void> _addColor(Pen pen) async {
    final picked = await showGnColorPopup(
      context,
      title: 'Añadir un color',
      current: pen.color,
    );
    if (picked == null || !mounted) return;
    final highlighter = pen is Highlighter;
    final colors = _slots(highlighter);
    if (!colors.any((c) => c.toARGB32() == picked.toARGB32())) {
      _saveSlots(highlighter, [...colors, picked]);
    }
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
          kind: .fountain,
          tooltip: t.editor.pens.fountainPen,
          selected: pen.icon == Pen.fountainPenIcon,
          pen: Pen.fountainPen,
        ),
        _penType(
          kind: .ballpoint,
          tooltip: t.editor.pens.ballpointPen,
          selected: pen.icon == Pen.ballpointPenIcon,
          pen: Pen.ballpointPen,
        ),
        _penType(
          kind: .pencil,
          tooltip: t.editor.pens.pencil,
          selected: pen is Pencil,
          pen: () => Pencil.currentPencil,
        ),
        _penType(
          kind: .highlighter,
          tooltip: t.editor.pens.highlighter,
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
          style: _style(index == sizeInUse, soft: true),
          icon: Container(
            width: 20,
            height: 2.0 + index * 2.5,
            decoration: BoxDecoration(
              color: _colors.onSurface,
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
      IconButton(
        key: const Key('gn-color-add'),
        tooltip: 'Añadir un color',
        onPressed: () => _addColor(pen),
        style: _style(false, soft: true),
        icon: const Icon(Symbols.add_circle_rounded, size: 24),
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
      child: _menuFace(GnLineIcon(current)),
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
      style: _style(selected),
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
        tooltip: partial ? 'Borrador estándar' : 'Borrador de trazos',
        initialValue: partial,
        onSelected: (value) =>
            _changed(() => stows.eraserPartial.value = value),
        itemBuilder: (context) => const [
          PopupMenuItem(value: true, child: Text('Borrador estándar')),
          PopupMenuItem(value: false, child: Text('Borrador de trazos')),
        ],
        child: _menuFace(
          Icon(
            partial ? Symbols.ink_eraser_rounded : Symbols.gesture_rounded,
            size: 22,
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
          style: _style(stows.eraserSize.value == size, soft: true),
          icon: Container(
            width: 12.0 + index * 6,
            height: 12.0 + index * 6,
            decoration: BoxDecoration(
              shape: .circle,
              border: Border.all(color: _colors.onSurface, width: 1.6),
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
      required String tooltip,
      required IconData icon,
      required bool value,
    }) => IconButton(
      key: Key('gn-lasso-$name'),
      tooltip: tooltip,
      isSelected: rect == value,
      onPressed: () => _changed(() => stows.gnLassoRect.value = value),
      icon: Icon(icon),
      style: _style(rect == value),
    );
    return [
      type(
        name: 'freehand',
        tooltip: 'Lazo a mano alzada',
        icon: Symbols.gesture_rounded,
        value: false,
      ),
      type(
        name: 'rect',
        tooltip: 'Lazo rectangular',
        icon: Symbols.crop_square_rounded,
        value: true,
      ),
      _divider,
      _lassoKindsButton(),
      if (!GnClipboard.isEmpty)
        IconButton(
          key: const Key('gn-lasso-paste'),
          tooltip: 'Pegar',
          onPressed: widget.onPaste,
          style: _style(false),
          icon: const Icon(Symbols.content_paste_rounded),
        ),
    ];
  }

  /// Boxes or the lines of the page, and how the words of a box look.
  List<Widget> _textOptions() {
    final lines = stows.gnTextLines.value;
    void pick(VoidCallback change) {
      _changed(change);
      widget.onTextOptions();
    }

    Widget way({
      required String name,
      required String tooltip,
      required IconData icon,
      required bool value,
    }) => IconButton(
      key: Key('gn-text-$name'),
      tooltip: tooltip,
      isSelected: lines == value,
      onPressed: () => pick(() => stows.gnTextLines.value = value),
      icon: Icon(icon),
      style: _style(lines == value),
    );

    return [
      way(
        name: 'box',
        tooltip: 'Recuadro: toca la página donde quieras escribir',
        icon: Symbols.select_all_rounded,
        value: false,
      ),
      way(
        name: 'lines',
        tooltip: 'Renglones: escribir en toda la página',
        icon: Symbols.notes_rounded,
        value: true,
      ),
      if (!lines) ...[
        _divider,
        for (final (index, name) in const [
          'Pequeña',
          'Mediana',
          'Grande',
        ].indexed)
          IconButton(
            key: Key('gn-text-size-$index'),
            tooltip: 'Letra ${name.toLowerCase()}',
            isSelected: stows.gnTextSize.value == index,
            onPressed: () => pick(() => stows.gnTextSize.value = index),
            style: _style(stows.gnTextSize.value == index, soft: true),
            icon: Text(
              'A',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 13.0 + index * 5,
                fontWeight: .w500,
                color: _colors.onSurface,
              ),
            ),
          ),
        _divider,
        for (final (index, color) in _slots(false).indexed)
          _ColorDot(
            key: Key('gn-text-color-$index'),
            color: color,
            selected: stows.gnTextColor.value == color.toARGB32(),
            onTap: () => pick(() => stows.gnTextColor.value = color.toARGB32()),
          ),
      ],
    ];
  }

  /// Opens the list of what the lasso picks up.
  Widget _lassoKindsButton() {
    final kinds = _lassoKinds;
    final on = kinds.where((kind) => kind.stow.value).length;
    return Builder(
      builder: (anchor) => IconButton(
        key: const Key('gn-lasso-include'),
        tooltip: on == kinds.length
            ? 'El lazo coge todo'
            : 'El lazo coge $on de ${kinds.length}',
        style: _style(false),
        onPressed: () => showGnDropdown<void>(
          anchor,
          width: 300,
          builder: (context) => StatefulBuilder(
            builder: (context, setList) => Column(
              mainAxisSize: .min,
              children: [
                const GnMenuTitle('Qué coge el lazo'),
                for (final kind in _lassoKinds)
                  SwitchListTile(
                    key: Key('gn-lasso-kind-${kind.name}'),
                    secondary: Icon(kind.icon),
                    title: Text(kind.label),
                    value: kind.stow.value,
                    onChanged: (value) {
                      setList(() => kind.stow.value = value);
                      if (mounted) _changed(() {});
                    },
                  ),
              ],
            ),
          ),
        ),
        // a dot while something is left out
        icon: Badge(
          isLabelVisible: on != kinds.length,
          smallSize: 7,
          backgroundColor: _colors.onSurface,
          child: const Icon(Symbols.filter_list_rounded),
        ),
      ),
    );
  }

  List<
    ({
      String name,
      String label,
      IconData icon,
      Stow<dynamic, bool, dynamic> stow,
    })
  >
  get _lassoKinds => [
    (
      name: 'ink',
      label: 'Escritura a mano',
      icon: Symbols.draw_rounded,
      stow: stows.gnLassoInk,
    ),
    (
      name: 'highlighter',
      label: 'Resaltador',
      icon: Symbols.ink_highlighter_rounded,
      stow: stows.gnLassoHighlighter,
    ),
    (
      name: 'shapes',
      label: 'Formas',
      icon: Symbols.interests_rounded,
      stow: stows.gnLassoShapes,
    ),
    (
      name: 'text',
      label: 'Cajas de texto',
      icon: Symbols.text_fields_rounded,
      stow: stows.gnLassoText,
    ),
    (
      name: 'images',
      label: 'Imágenes y pegatinas',
      icon: Symbols.image_rounded,
      stow: stows.gnLassoImages,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final children = switch (actions.currentTool) {
      final Pen pen => _penOptions(pen),
      Eraser() => _eraserOptions(),
      Select() => _selectOptions(),
      _ when actions.textEditing => _textOptions(),
      _ => const <Widget>[],
    };
    if (children.isEmpty) return const SizedBox.shrink();

    // a dark box of its own, like a pencil case set into the bar
    return GnPill(
      elevation: 0,
      child: SingleChildScrollView(
        scrollDirection: .horizontal,
        child: Row(mainAxisSize: .min, spacing: 2, children: children),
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
    final colors = ColorScheme.of(context);
    return InkResponse(
      onTap: onTap,
      radius: 20,
      // the chosen color gets a ring around it, with a gap
      child: Container(
        width: 30,
        height: 30,
        margin: const .symmetric(horizontal: 3, vertical: 5),
        padding: const .all(2.5),
        decoration: BoxDecoration(
          shape: .circle,
          border: Border.all(
            color: selected ? colors.onSurface : Colors.transparent,
            width: 2,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: .circle,
            color: color,
            border: Border.all(color: colors.onSurface.withValues(alpha: 0.3)),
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
