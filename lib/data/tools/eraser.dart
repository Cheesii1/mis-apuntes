import 'dart:math';
import 'dart:ui';

import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:sbn/tool_id.dart';

double square(double x) => x * x;
double sqrDistanceBetween(Offset p1, Offset p2) =>
    square(p1.dx - p2.dx) + square(p1.dy - p2.dy);

class Eraser extends Tool {
  final double? _size;
  final bool? _partial;

  double get size => _size ?? stows.eraserSize.value.toDouble();
  double get sqrSize => square(size);

  /// Whether to rub out only what is touched instead of whole strokes.
  bool get partial => _partial ?? stows.eraserPartial.value;

  List<Stroke> _erased = [];
  List<Stroke> _removed = [], _added = [];

  new({double? size, bool? partial}) : _size = size, _partial = partial;

  /// Rubs out the ink between [from] and [to], replacing the touched
  /// [strokes] with what is left of them.
  void rubOut(Offset from, Offset to, List<Stroke> strokes) {
    final steps = max(1, ((to - from).distance / max(size / 2, 1)).ceil());
    for (var step = 1; step <= steps; step++) {
      _rubOutAt(Offset.lerp(from, to, step / steps)!, strokes);
    }
  }

  void _rubOutAt(Offset position, List<Stroke> strokes) {
    for (var i = strokes.length - 1; i >= 0; i--) {
      final stroke = strokes[i];
      if (!stroke.mayTouch(position, size)) continue;
      final pieces = stroke.erasedBy(position, size);
      if (pieces == null) continue;
      strokes.replaceRange(i, i + 1, pieces);
      // a piece made earlier in this drag was never in the saved note
      if (!_added.remove(stroke)) _removed.add(stroke);
      _added.addAll(pieces);
    }
  }

  /// The strokes replaced during this drag, and their replacements.
  (List<Stroke> removed, List<Stroke> added) takeRubbedOut() {
    final result = (_removed, _added);
    _removed = [];
    _added = [];
    return result;
  }

  @override
  ToolId get toolId => .eraser;

  /// Returns any [strokes] that are close to the given [eraserPos].
  List<Stroke> checkForOverlappingStrokes(
    Offset eraserPos,
    List<Stroke> strokes,
  ) {
    final List<Stroke> overlapping = [];
    for (int i = 0; i < strokes.length; i++) {
      final stroke = strokes[i];
      if (_shouldStrokeBeErased(eraserPos, stroke, sqrSize)) {
        overlapping.add(stroke);
        _erased.add(stroke);
      }
    }
    return overlapping;
  }

  /// Returns the strokes that have been erased during this drag.
  List<Stroke> onDragEnd() {
    final List<Stroke> erased = _erased;
    _erased = [];
    return erased;
  }

  static bool _shouldStrokeBeErased(
    Offset eraserPos,
    Stroke stroke,
    double sqrSize,
  ) {
    if (stroke.length <= 3) {
      if (stroke.lowQualityPath.contains(eraserPos)) return true;
    }

    /// skip checking every few vertices for performance
    final int verticesToSkip = switch (stroke.lowQualityPolygon.length) {
      < 100 => 0,
      < 1000 => 1,
      _ => 2,
    };

    for (
      int i = 0;
      i < stroke.lowQualityPolygon.length;
      i += verticesToSkip + 1
    ) {
      final Offset strokeVertex = stroke.lowQualityPolygon[i];
      if (sqrDistanceBetween(strokeVertex, eraserPos) <= sqrSize) return true;
    }
    return false;
  }
}
