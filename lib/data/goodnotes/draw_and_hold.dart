import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/goodnotes/shapes.dart';

/// "Draw and hold": if the pen stays still before being lifted,
/// what was drawn turns into a straight line or a shape.
class GnDrawAndHold {
  new({this.delay = const Duration(milliseconds: 550)});

  final Duration delay;

  /// How far the pen may tremble, in screen pixels, and still count as still.
  static const stillRadius = 6.0;

  /// Smaller drawings are left alone, so handwriting is never changed.
  static const minSize = 60.0;

  /// Without holding, the limits are higher, so that letters, numbers and
  /// their strokes are not taken for shapes. In page units: a page is about
  /// 1000 wide and handwriting 20 to 50 tall.
  static const minTidyLine = 100.0, minTidyShape = 80.0;

  /// The clean version of [stroke], just drawn, if it is clearly a line or a
  /// shape. Highlighter strokes are only ever made straight.
  static Stroke? tidy(Stroke stroke) => recognize(
    stroke,
    minLine: minTidyLine,
    minShape: minTidyShape,
    strict: true,
    linesOnly: stroke.toolId == .highlighter,
  )?.$1;

  Timer? _timer;
  Offset _anchor = .zero;
  VoidCallback? _onStill;

  /// The shape that replaces the stroke, once it was held.
  Stroke? get shape => _shape;
  Stroke? _shape;

  /// The two ends of a held line, which can still be moved.
  (Offset, Offset)? _line;

  void start(Offset screen, VoidCallback onStill) {
    cancel();
    _onStill = onStill;
    _restart(screen);
  }

  void moved(Offset screen) {
    if (_shape != null || _onStill == null) return;
    if ((screen - _anchor).distance > stillRadius) _restart(screen);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _onStill = null;
    _shape = null;
    _line = null;
  }

  void _restart(Offset screen) {
    _anchor = screen;
    _timer?.cancel();
    _timer = Timer(delay, () => _onStill?.call());
  }

  /// Turns [stroke], the one on screen, into the shape it looks like.
  /// Returns false if it looks like none.
  bool snap(Stroke stroke) {
    final shape = recognize(stroke);
    if (shape == null) return false;
    _shape = shape.$1;
    _line = shape.$3;
    _show(stroke, shape.$2);
    return true;
  }

  /// After snapping to a line, the pen can still move its end.
  void dragLineEnd(Stroke onScreen, Offset position) {
    final line = _line, shape = _shape;
    if (line == null || shape == null) return;
    final points = _linePoints(line.$1, position);
    shape.setPoints(points);
    _line = (line.$1, position);
    if (!identical(shape, onScreen)) onScreen.setPoints(points);
  }

  static void _show(Stroke onScreen, List<Offset> points) {
    onScreen.options
      ..thinning = 0
      ..smoothing = 0
      ..streamline = 0
      ..simulatePressure = false
      ..start.taperEnabled = false
      ..end.taperEnabled = false;
    onScreen
      ..pressureEnabled = false
      ..setPoints(points);
  }

  static List<Offset> _linePoints(Offset from, Offset to) {
    final (a, b) = Stroke.snapLine(
      .fromOffset(offset: from),
      .fromOffset(offset: to),
    );
    return pointsThrough([a, b]);
  }

  /// The stroke to keep, the points to show while held,
  /// and the ends if it is a line. Null if [stroke] looks like nothing.
  /// With [strict], only what follows the line or shape closely counts.
  static (Stroke, List<Offset>, (Offset, Offset)?)? recognize(
    Stroke stroke, {
    double minLine = minSize,
    double minShape = minSize,
    bool strict = false,
    bool linesOnly = false,
  }) {
    final points = stroke.centerLine;
    if (points.length < 3) return null;
    final box = _boundsOf(points);
    if (box.longestSide < min(minLine, minShape)) return null;

    var length = 0.0;
    for (var i = 1; i < points.length; i++) {
      length += (points[i] - points[i - 1]).distance;
    }
    final from = points.first, to = points.last;
    final gap = (to - from).distance;

    Stroke polyline(List<Offset> through) =>
        Stroke(
            color: stroke.color,
            pressureEnabled: false,
            options: stroke.options.copyWith(
              thinning: 0,
              smoothing: 0,
              streamline: 0,
              simulatePressure: false,
              isComplete: true,
            ),
            pageIndex: stroke.pageIndex,
            page: stroke.page,
            toolId: stroke.toolId,
          )
          ..lineStyle = stroke.lineStyle
          ..addPoints(through);

    // open: only a straight line
    if (gap > length * 0.2) {
      // going back and forth along a line is not a line
      if (gap < minLine || length > gap * 1.25) return null;
      final tolerance = strict ? max(4.0, gap * 0.04) : max(6.0, gap * 0.07);
      final straight = points.every(
        (point) => _distanceToSegment(point, from, to) <= tolerance,
      );
      if (!straight) return null;
      final line = _linePoints(from, to);
      return (polyline(line), line, (from, to));
    }

    if (linesOnly) return null;
    if (box.longestSide < minShape || box.shortestSide < minShape / 2) {
      return null;
    }
    final corners = _corners(points, box.size.bottomRight(.zero).distance);
    final ellipseError = _ellipseError(points, box);
    final rectError = _rectError(points, box);
    const goodFit = 0.09;

    if (corners.length != 3 || ellipseError < goodFit) {
      if (rectError < goodFit && rectError < ellipseError) {
        return (
          RectangleStroke(
            color: stroke.color,
            pressureEnabled: false,
            options: stroke.options.copyWith(),
            pageIndex: stroke.pageIndex,
            page: stroke.page,
            toolId: stroke.toolId,
            rect: box,
          )..lineStyle = stroke.lineStyle,
          shapeOutline(.square, box.topLeft, box.bottomRight),
          null,
        );
      }
      if (ellipseError < goodFit) {
        final outline = shapeOutline(.circle, box.topLeft, box.bottomRight);
        final round = (box.width - box.height).abs() < box.longestSide * 0.15;
        return (
          round
              ? (CircleStroke(
                  color: stroke.color,
                  pressureEnabled: false,
                  options: stroke.options.copyWith(),
                  pageIndex: stroke.pageIndex,
                  page: stroke.page,
                  toolId: stroke.toolId,
                  center: box.center,
                  radius: (box.width + box.height) / 4,
                )..lineStyle = stroke.lineStyle)
              : polyline(outline),
          outline,
          null,
        );
      }
    }

    // triangles, rhombuses and other shapes with few corners
    if (corners.length != 3 && corners.length != 4) return null;
    // a scribble can have few corners too
    if (strict &&
        _polygonError(points, corners) >
            box.size.bottomRight(.zero).distance * 0.025) {
      return null;
    }
    final polygon = pointsThrough([...corners, corners.first]);
    return (polyline(polygon), polygon, null);
  }

  static Rect _boundsOf(List<Offset> points) {
    var rect = points.first & Size.zero;
    for (final point in points) {
      rect = rect.expandToInclude(point & Size.zero);
    }
    return rect;
  }

  static double _distanceToSegment(Offset point, Offset a, Offset b) {
    final along = b - a, to = point - a;
    final squared = along.distanceSquared;
    if (squared == 0) return to.distance;
    final t = ((to.dx * along.dx + to.dy * along.dy) / squared).clamp(0.0, 1.0);
    return (point - (a + along * t)).distance;
  }

  /// How far the points are from the sides of the polygon, on average.
  static double _polygonError(List<Offset> points, List<Offset> corners) {
    var total = 0.0;
    for (final point in points) {
      total += [
        for (var i = 0; i < corners.length; i++)
          _distanceToSegment(
            point,
            corners[i],
            corners[(i + 1) % corners.length],
          ),
      ].reduce(min);
    }
    return total / points.length;
  }

  /// How far the points are from the ellipse that fills [box], on average.
  static double _ellipseError(List<Offset> points, Rect box) {
    var total = 0.0;
    for (final point in points) {
      final x = (point.dx - box.center.dx) / (box.width / 2);
      final y = (point.dy - box.center.dy) / (box.height / 2);
      total += (sqrt(x * x + y * y) - 1).abs();
    }
    return total / points.length;
  }

  /// How far the points are from the sides of [box], on average.
  static double _rectError(List<Offset> points, Rect box) {
    var total = 0.0;
    for (final point in points) {
      total += [
        (point.dx - box.left).abs(),
        (point.dx - box.right).abs(),
        (point.dy - box.top).abs(),
        (point.dy - box.bottom).abs(),
      ].reduce(min);
    }
    return total / points.length / (box.shortestSide / 2);
  }

  /// The corners of a closed drawing (Douglas-Peucker).
  static List<Offset> _corners(List<Offset> points, double diagonal) {
    final tolerance = diagonal * 0.08;
    List<Offset> simplify(List<Offset> part) {
      var worst = 0.0, index = 0;
      for (var i = 1; i < part.length - 1; i++) {
        final distance = _distanceToSegment(part[i], part.first, part.last);
        if (distance > worst) {
          worst = distance;
          index = i;
        }
      }
      if (worst <= tolerance) return [part.first, part.last];
      return [
        ...simplify(part.sublist(0, index + 1)),
        ...simplify(part.sublist(index)).skip(1),
      ];
    }

    // split at the point farthest from where it started
    var far = 0;
    for (var i = 1; i < points.length; i++) {
      if ((points[i] - points.first).distance >
          (points[far] - points.first).distance) {
        far = i;
      }
    }
    final corners = [
      ...simplify(points.sublist(0, far + 1)),
      ...simplify(points.sublist(far)).skip(1),
    ]..removeLast();

    // drop the points in the middle of a side, e.g. where it started
    for (var i = 0; i < corners.length && corners.length > 3; i++) {
      final before = corners[(i - 1) % corners.length];
      final after = corners[(i + 1) % corners.length];
      if (_distanceToSegment(corners[i], before, after) <= tolerance) {
        corners.removeAt(i);
        i = -1;
      }
    }
    return corners;
  }
}
