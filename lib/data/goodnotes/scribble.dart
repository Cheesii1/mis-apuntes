import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_stroke.dart';

/// Scratching over something to rub it out, as in Goodnotes.
abstract class GnScribble {
  /// How many times the pen has to go one way and back.
  static const minPasses = 5;

  /// Smaller than this, in page units, it's a dot and not a scratching.
  static const _minSize = 30.0;

  /// The strokes of [strokes] that [scribble] scratches out: none if it isn't
  /// a scratching, so writing on blank paper always stays.
  static List<Stroke> covered(Stroke scribble, List<Stroke> strokes) {
    final line = scribble.centerLine;
    final axis = _axis(line);
    if (axis == null) return const [];

    // where a pass turns back it only brushes what it touches, such as the
    // ruled line the letters of "mmm" sit on: that doesn't scratch it out
    var lowest = double.infinity, highest = double.negativeInfinity;
    for (final point in line) {
      lowest = min(lowest, _dot(point, axis));
      highest = max(highest, _dot(point, axis));
    }
    final margin = (highest - lowest) * 0.15;
    bool midway(Offset point) {
      final t = _dot(point, axis);
      return t > lowest + margin && t < highest - margin;
    }

    final bounds = _bounds(line);
    final area = Path()..addPolygon(_hull(line), true);
    return [
      for (final stroke in strokes)
        if (stroke.centerLine.isNotEmpty &&
            _bounds(stroke.centerLine).overlaps(bounds.inflate(1)) &&
            _scratches(line, area, _dense(stroke.centerLine), midway))
          stroke,
    ];
  }

  /// Whether [line] goes back and forth like a scratching out. Circles drawn
  /// over and over don't count: they go back and forth both ways at once.
  static bool isScribble(List<Offset> line) => _axis(line) != null;

  /// The direction of the passes of [line], or null if it isn't a scratching.
  static Offset? _axis(List<Offset> line) {
    if (line.length < 8) return null;
    final size = _bounds(line).size;
    if (max(size.width, size.height) < _minSize) return null;

    // the way the pen mostly went, whichever of the two senses
    var sumX = 0.0, sumY = 0.0;
    for (var i = 1; i < line.length; i++) {
      final step = line[i] - line[i - 1];
      if (step.distance == 0) continue;
      sumX += (step.dx * step.dx - step.dy * step.dy) / step.distance;
      sumY += 2 * step.dx * step.dy / step.distance;
    }
    final axis = Offset.fromDirection(atan2(sumY, sumX) / 2);
    final across = Offset(-axis.dy, axis.dx);

    final length = _extent(line, axis);
    if (length < _minSize) return null;
    final passes = _passes(line, axis, length * 0.5);
    if (passes < minPasses) return null;

    final turns = max(_extent(line, across) * 0.4, length * 0.15);
    return _passes(line, across, turns) <= passes / 2 ? axis : null;
  }

  static double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  static double _extent(List<Offset> line, Offset axis) {
    var lowest = double.infinity, highest = double.negativeInfinity;
    for (final point in line) {
      final t = _dot(point, axis);
      lowest = min(lowest, t);
      highest = max(highest, t);
    }
    return highest - lowest;
  }

  /// How many times [line] goes one way or the other along [axis], not
  /// counting going back less than [slack].
  static int _passes(List<Offset> line, Offset axis, double slack) {
    var passes = 1, direction = 0.0;
    var furthest = _dot(line.first, axis);
    for (final point in line) {
      final t = _dot(point, axis);
      if (direction == 0) {
        if ((t - furthest).abs() >= slack) {
          direction = (t - furthest).sign;
          furthest = t;
        }
      } else if ((t - furthest) * direction > 0) {
        furthest = t;
      } else if ((furthest - t) * direction >= slack) {
        direction = -direction;
        furthest = t;
        passes++;
      }
    }
    return passes;
  }

  /// Mostly under the scribble, or crossed by it more than once, [midway]
  /// along its passes.
  static bool _scratches(
    List<Offset> scribble,
    Path area,
    List<Offset> line,
    bool Function(Offset) midway,
  ) {
    final inside = line.where(area.contains).length;
    if (inside >= line.length * 0.6) return true;

    var crossings = 0;
    for (var i = 1; i < scribble.length; i++) {
      for (var j = 1; j < line.length; j++) {
        if (midway(scribble[i]) &&
            _cross(scribble[i - 1], scribble[i], line[j - 1], line[j]) &&
            ++crossings >= 2) {
          return true;
        }
      }
    }
    return false;
  }

  static bool _cross(Offset a, Offset b, Offset c, Offset d) {
    double side(Offset from, Offset to, Offset p) =>
        (to.dx - from.dx) * (p.dy - from.dy) -
        (to.dy - from.dy) * (p.dx - from.dx);
    // a point right on the other segment counts as on one side of it, so a
    // crossing through a joint is counted once
    return (side(a, b, c) > 0) != (side(a, b, d) > 0) &&
        (side(c, d, a) > 0) != (side(c, d, b) > 0);
  }

  /// [line] with points never far apart, so that a long straight line counts
  /// as much as handwriting does.
  static List<Offset> _dense(List<Offset> line) => [
    line.first,
    for (var i = 1; i < line.length; i++)
      for (
        var step = 1, steps = max(1, (line[i] - line[i - 1]).distance ~/ 10);
        step <= steps;
        step++
      )
        Offset.lerp(line[i - 1], line[i], step / steps)!,
  ];

  static Rect _bounds(List<Offset> line) {
    var rect = line.first & Size.zero;
    for (final point in line) {
      rect = Rect.fromLTRB(
        min(rect.left, point.dx),
        min(rect.top, point.dy),
        max(rect.right, point.dx),
        max(rect.bottom, point.dy),
      );
    }
    return rect;
  }

  /// The outline around all of [points].
  static List<Offset> _hull(List<Offset> points) {
    final sorted = [...points]
      ..sort(
        (a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy),
      );
    List<Offset> half(Iterable<Offset> points) {
      final hull = <Offset>[];
      for (final point in points) {
        while (hull.length >= 2) {
          final a = hull[hull.length - 2], b = hull.last;
          final turn =
              (b.dx - a.dx) * (point.dy - a.dy) -
              (b.dy - a.dy) * (point.dx - a.dx);
          if (turn > 0) break;
          hull.removeLast();
        }
        hull.add(point);
      }
      return hull..removeLast();
    }

    return [...half(sorted), ...half(sorted.reversed)];
  }
}
