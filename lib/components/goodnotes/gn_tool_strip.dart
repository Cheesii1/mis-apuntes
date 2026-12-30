import 'dart:math';

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/toolbar/selection_bar.dart';
import 'package:saber/components/toolbar/toolbar.dart';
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
    required this.onToggleColors,
    required this.onToggleSizeSlider,
    required this.onChanged,
  });

  final Toolbar actions;
  final VoidCallback onToggleColors, onToggleSizeSlider, onChanged;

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
    onPressed: () => actions.setTool(pen()),
    icon: FaIcon(icon! as FaIconData, size: 16),
    style: IconButton.styleFrom(
      backgroundColor: selected ? GnColors.accent.withValues(alpha: 0.5) : null,
      foregroundColor: Colors.white,
    ),
  );

  List<Widget> _penOptions(Pen pen) {
    final highlighter = pen is Highlighter;
    final sizes = highlighter
        ? const [30.0, 50.0, 80.0]
        : const [2.0, 5.0, 10.0];
    final colors = highlighter
        ? GnToolStrip._highlighterColors
        : GnToolStrip._inkColors;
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
              : _changed(() => pen.options.size = size),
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
          selected: argb == color.toARGB32(),
          onTap: () => actions.setColor(color),
        ),
      IconButton(
        key: const Key('gn-more-colors'),
        tooltip: t.editor.toolbar.toggleColors,
        onPressed: widget.onToggleColors,
        icon: const Icon(Icons.expand_circle_down, color: Colors.white),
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

  List<Widget> _selectOptions(Select select) {
    if (!select.doneSelecting) {
      return const [
        Padding(
          padding: .all(8),
          child: Text(
            'Rodea lo que quieras mover',
            style: TextStyle(color: Colors.white),
          ),
        ),
      ];
    }
    return [
      SelectionBar(
        duplicateSelection: actions.duplicateSelection,
        deleteSelection: actions.deleteSelection,
      ),
      _divider,
      for (final (index, color) in GnToolStrip._inkColors.indexed)
        _ColorDot(
          key: Key('gn-color-$index'),
          color: color,
          selected: false,
          onTap: () => actions.setColor(color),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final children = switch (actions.currentTool) {
      final Pen pen => _penOptions(pen),
      Eraser() => _eraserOptions(),
      final Select select => _selectOptions(select),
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
        width: 24,
        height: 24,
        margin: const .symmetric(horizontal: 4, vertical: 8),
        decoration: BoxDecoration(
          shape: .circle,
          color: color,
          border: Border.all(
            color: selected ? Colors.white : Colors.white24,
            width: selected ? 3 : 1,
          ),
        ),
      ),
    );
  }
}
