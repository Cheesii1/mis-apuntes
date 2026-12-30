import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/goodnotes/shapes.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:sbn/tool_id.dart';

/// Draws the chosen [shape] by dragging from one corner to the other.
/// It shares color and thickness with the shape pen.
class GnShapeTool extends Pen {
  new()
    : super(
        name: t.editor.pens.shapePen,
        sizeMin: 1,
        sizeMax: 25,
        sizeStep: 1,
        icon: Icons.category_outlined,
        options: stows.lastShapePenOptions.value,
        pressureEnabled: false,
        color: Color(stows.lastShapePenColor.value),
        toolId: ToolId.shapePen,
      );

  /// Without translations or saved preferences.
  @visibleForTesting
  new test()
    : super(
        name: 'shapes',
        sizeMin: 1,
        sizeMax: 25,
        sizeStep: 1,
        icon: Icons.category_outlined,
        options: Pen.shapePenOptions,
        pressureEnabled: false,
        color: Colors.black,
        toolId: ToolId.shapePen,
      );

  static var shape = GnShape.square;

  static const _minDrag = 5.0;

  Offset? _start, _end;

  @override
  void onDragStart(
    Offset position,
    EditorPage page,
    int pageIndex,
    double? pressure,
  ) {
    _start = position;
    super.onDragStart(position, page, pageIndex, pressure);
  }

  @override
  void onDragUpdate(Offset position, double? pressure) {
    final stroke = Pen.currentStroke, start = _start;
    if (stroke == null || start == null) return;
    _end = position;
    Pen.currentStroke = Stroke(
      color: color,
      pressureEnabled: false,
      options: stroke.options
        ..smoothing = 0
        ..streamline = 0,
      pageIndex: stroke.pageIndex,
      page: stroke.page,
      toolId: toolId,
    )..addPoints(shapeOutline(shape, start, position));
  }

  @override
  Stroke? onDragEnd() {
    final stroke = super.onDragEnd();
    final start = _start, end = _end;
    _start = _end = null;
    if (stroke == null || start == null || end == null) return null;
    if ((end - start).distance < _minDrag) return null;

    final box = Rect.fromPoints(start, end);
    final roundish = (box.width - box.height).abs() < box.longestSide * 0.15;
    return switch (shape) {
      .square => RectangleStroke(
        color: color,
        pressureEnabled: false,
        options: stroke.options,
        pageIndex: stroke.pageIndex,
        page: stroke.page,
        toolId: toolId,
        rect: box,
      ),
      .circle when roundish => CircleStroke(
        color: color,
        pressureEnabled: false,
        options: stroke.options,
        pageIndex: stroke.pageIndex,
        page: stroke.page,
        toolId: toolId,
        center: box.center,
        radius: (box.width + box.height) / 4,
      ),
      _ => stroke,
    };
  }
}
