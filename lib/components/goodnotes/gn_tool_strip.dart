import 'dart:math';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_dropdown.dart';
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
import 'package:stow/stow.dart';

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

  /// A key in the ink of the tool, like the tools.
  ButtonStyle _style(
    bool selected, {
    GnInk ink = GnInk.blue,
    Size size = const Size(38, 46),
  }) => gnKeyStyle(_colors, ink.of(_colors), solid: selected, radius: 10)
      .copyWith(
        padding: const WidgetStatePropertyAll(.only(bottom: 3)),
        minimumSize: WidgetStatePropertyAll(size),
        fixedSize: WidgetStatePropertyAll(size),
        maximumSize: WidgetStatePropertyAll(size),
        tapTargetSize: .shrinkWrap,
        visualDensity: VisualDensity.standard,
      );

  Widget _penType({
    required String name,
    required String label,
    required String tooltip,
    required IconData icon,
    required bool selected,
    required Pen Function() pen,
  }) => IconButton(
    key: Key('gn-pen-$name'),
    tooltip: tooltip,
    isSelected: selected,
    onPressed: () => selected ? _openPenSettings() : actions.setTool(pen()),
    icon: _named(
      label,
      Icon(icon, size: 20, fill: 1),
      selected ? gnOnInk(_ink(name).of(_colors)) : _colors.onSurface,
    ),
    style: _style(selected, ink: _ink(name), size: const Size(46, 48)),
  );

  static GnInk _ink(String pen) =>
      pen == 'highlighter' ? GnInk.amber : GnInk.blue;

  /// An icon with its name under it.
  Widget _named(String label, Widget icon, Color color) => Column(
    mainAxisSize: .min,
    children: [
      icon,
      Text(
        label,
        maxLines: 1,
        softWrap: false,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          height: 1.25,
          fontWeight: .w700,
          letterSpacing: -0.1,
        ),
      ),
    ],
  );

  /// The face of a button that opens a menu.
  Widget _chip(GnInk ink, Widget child) => Container(
    height: 42,
    margin: const .symmetric(horizontal: 3),
    padding: const .fromLTRB(10, 0, 6, 3),
    decoration: ShapeDecoration(
      color: gnSoftInk(_colors, ink.of(_colors)),
      shape: GnKeyBorder(
        lipColor: gnLipInk(_colors, ink.of(_colors)),
        borderRadius: const .all(.circular(10)),
      ),
    ),
    child: child,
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
          label: 'Pluma',
          tooltip: t.editor.pens.fountainPen,
          icon: Symbols.stylus_fountain_pen_rounded,
          selected: pen.icon == Pen.fountainPenIcon,
          pen: Pen.fountainPen,
        ),
        _penType(
          name: 'ballpoint',
          label: 'Boli',
          tooltip: t.editor.pens.ballpointPen,
          icon: Symbols.stylus_pen_rounded,
          selected: pen.icon == Pen.ballpointPenIcon,
          pen: Pen.ballpointPen,
        ),
        _penType(
          name: 'pencil',
          label: 'Lápiz',
          tooltip: t.editor.pens.pencil,
          icon: Symbols.stylus_pencil_rounded,
          selected: pen is Pencil,
          pen: () => Pencil.currentPencil,
        ),
        _penType(
          name: 'highlighter',
          label: 'Fluor',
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
          style: _style(index == sizeInUse, ink: .slate),
          icon: Container(
            width: 20,
            height: 2.0 + index * 2.5,
            decoration: BoxDecoration(
              color: index == sizeInUse
                  ? gnOnInk(GnInk.slate.of(_colors))
                  : _colors.onSurface,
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
      child: _chip(
        GnInk.slate,
        Row(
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
      style: _style(selected, ink: .orange, size: const Size(36, 46)),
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
        child: _chip(
          GnInk.pink,
          Row(
            mainAxisSize: .min,
            children: [
              Text(
                partial ? 'Estándar' : 'De trazos',
                style: const TextStyle(fontWeight: .w700),
              ),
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
          style: _style(
            stows.eraserSize.value == size,
            ink: .pink,
            size: const Size(44, 46),
          ),
          icon: Container(
            width: 14.0 + index * 7,
            height: 14.0 + index * 7,
            decoration: BoxDecoration(
              shape: .circle,
              color: stows.eraserSize.value == size
                  ? Colors.white.withValues(alpha: 0.35)
                  : Colors.transparent,
              border: Border.all(
                color: stows.eraserSize.value == size
                    ? gnOnInk(GnInk.pink.of(_colors))
                    : GnInk.pink.of(_colors),
                width: 1.8,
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
      icon: Icon(icon, size: 18, fill: 1),
      label: Text(label),
      style:
          gnKeyStyle(
            _colors,
            GnInk.violet.of(_colors),
            solid: rect == value,
            radius: 10,
          ).copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(0, 42)),
            padding: const WidgetStatePropertyAll(.fromLTRB(12, 0, 14, 3)),
          ),
    );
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
      _lassoKindsButton(),
      if (!GnClipboard.isEmpty)
        IconButton(
          key: const Key('gn-lasso-paste'),
          tooltip: 'Pegar',
          onPressed: widget.onPaste,
          style: _style(false, ink: .violet),
          icon: const Icon(Symbols.content_paste_rounded, fill: 1),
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
      required String label,
      required String tooltip,
      required IconData icon,
      required bool value,
    }) => Tooltip(
      message: tooltip,
      child: TextButton.icon(
        key: Key('gn-text-$name'),
        onPressed: () => pick(() => stows.gnTextLines.value = value),
        icon: Icon(icon, size: 18),
        label: Text(label),
        style:
            gnKeyStyle(
              _colors,
              GnInk.blue.of(_colors),
              solid: lines == value,
              radius: 10,
            ).copyWith(
              minimumSize: const WidgetStatePropertyAll(Size(0, 42)),
              padding: const WidgetStatePropertyAll(.fromLTRB(12, 0, 14, 3)),
            ),
      ),
    );

    return [
      way(
        name: 'box',
        label: 'Recuadro',
        tooltip: 'Toca la página donde quieras escribir',
        icon: Symbols.select_all_rounded,
        value: false,
      ),
      way(
        name: 'lines',
        label: 'Renglones',
        tooltip: 'Escribir en toda la página, como en un documento',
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
            style: _style(
              stows.gnTextSize.value == index,
              ink: .blue,
              size: const Size(44, 46),
            ),
            icon: Text(
              'A',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 13.0 + index * 5,
                fontWeight: .w700,
                color: stows.gnTextSize.value == index
                    ? gnOnInk(GnInk.blue.of(_colors))
                    : _colors.onSurface,
              ),
            ),
          ),
        _divider,
        for (final (index, color) in GnToolStrip._inkColors.indexed)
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
      builder: (anchor) => TextButton.icon(
        key: const Key('gn-lasso-include'),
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
                    secondary: GnIconTile(
                      ink: kind.ink,
                      size: 34,
                      child: Icon(kind.icon),
                    ),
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
        icon: const Icon(Symbols.filter_list_rounded, size: 18),
        label: Text(
          on == kinds.length ? 'Coge todo' : 'Coge $on de ${kinds.length}',
        ),
        style:
            gnKeyStyle(
              _colors,
              GnInk.violet.of(_colors),
              solid: false,
              radius: 10,
            ).copyWith(
              minimumSize: const WidgetStatePropertyAll(Size(0, 42)),
              padding: const WidgetStatePropertyAll(.fromLTRB(12, 0, 14, 3)),
            ),
      ),
    );
  }

  List<
    ({
      String name,
      String label,
      IconData icon,
      GnInk ink,
      Stow<dynamic, bool, dynamic> stow,
    })
  >
  get _lassoKinds => [
    (
      name: 'ink',
      label: 'Escritura a mano',
      icon: Symbols.draw_rounded,
      ink: .blue,
      stow: stows.gnLassoInk,
    ),
    (
      name: 'highlighter',
      label: 'Resaltador',
      icon: Symbols.ink_highlighter_rounded,
      ink: .amber,
      stow: stows.gnLassoHighlighter,
    ),
    (
      name: 'shapes',
      label: 'Formas',
      icon: Symbols.interests_rounded,
      ink: .orange,
      stow: stows.gnLassoShapes,
    ),
    (
      name: 'text',
      label: 'Cajas de texto',
      icon: Symbols.text_fields_rounded,
      ink: .violet,
      stow: stows.gnLassoText,
    ),
    (
      name: 'images',
      label: 'Imágenes y pegatinas',
      icon: Symbols.image_rounded,
      ink: .teal,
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

    return SingleChildScrollView(
      scrollDirection: .horizontal,
      child: Row(mainAxisSize: .min, spacing: 3, children: children),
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
            boxShadow: [
              BoxShadow(
                color: Color.lerp(color, Colors.black, 0.4)!,
                offset: const Offset(0, 2),
              ),
            ],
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
