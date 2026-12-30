import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/goodnotes/shapes.dart';

/// A clean figure, as the shapes tool would draw it.
sealed class GnFigure {
  const new();

  /// The points of the line that shows it.
  List<Offset> get outline;

  /// The figure after the pen that holds it went from [from] to [to].
  GnFigure dragged(Offset from, Offset to);

  /// The figure as a stroke with the color and thickness of [drawn].
  Stroke strokeLike(Stroke drawn) =>
      Stroke(
          color: drawn.color,
          pressureEnabled: false,
          options: drawn.options.copyWith(
            thinning: 0,
            smoothing: 0,
            streamline: 0,
            simulatePressure: false,
            isComplete: true,
          ),
          pageIndex: drawn.pageIndex,
          page: drawn.page,
          toolId: drawn.toolId,
        )
        ..lineStyle = drawn.lineStyle
        ..addPoints(outline);
}

/// Resized figures don't get thinner than this.
const _thinnest = 4.0;

class GnLine extends GnFigure {
  const new(this.from, this.to);

  final Offset from, to;

  @override
  List<Offset> get outline {
    final (a, b) = Stroke.snapLine(
      .fromOffset(offset: from),
      .fromOffset(offset: to),
    );
    return pointsThrough([a, b]);
  }

  /// The end follows the pen.
  @override
  GnLine dragged(Offset from, Offset to) => GnLine(this.from, to);
}

/// The corner of [box] nearest to [pen], and the one opposite to it.
(Offset, Offset) _grabbed(Rect box, Offset pen) {
  final corners = [box.topLeft, box.topRight, box.bottomRight, box.bottomLeft];
  var near = 0;
  for (var i = 1; i < 4; i++) {
    if ((corners[i] - pen).distance < (corners[near] - pen).distance) near = i;
  }
  return (corners[near], corners[(near + 2) % 4]);
}

class GnBox extends GnFigure {
  const new(this.rect);

  final Rect rect;

  @override
  List<Offset> get outline =>
      shapeOutline(.square, rect.topLeft, rect.bottomRight);

  @override
  Stroke strokeLike(Stroke drawn) => RectangleStroke(
    color: drawn.color,
    pressureEnabled: false,
    options: drawn.options.copyWith(),
    pageIndex: drawn.pageIndex,
    page: drawn.page,
    toolId: drawn.toolId,
    rect: rect,
  )..lineStyle = drawn.lineStyle;

  /// Like the shapes tool: one corner follows, the opposite one stays.
  @override
  GnBox dragged(Offset from, Offset to) {
    final (corner, anchor) = _grabbed(rect, from);
    final box = Rect.fromPoints(anchor, corner + (to - from));
    return box.shortestSide < _thinnest ? this : GnBox(box);
  }
}

/// An ellipse, or a circle if [rect] is a square.
class GnOval extends GnFigure {
  const new(this.rect);

  final Rect rect;

  @override
  List<Offset> get outline =>
      shapeOutline(.circle, rect.topLeft, rect.bottomRight);

  @override
  Stroke strokeLike(Stroke drawn) {
    if ((rect.width - rect.height).abs() > 0.01) return super.strokeLike(drawn);
    return CircleStroke(
      color: drawn.color,
      pressureEnabled: false,
      options: drawn.options.copyWith(),
      pageIndex: drawn.pageIndex,
      page: drawn.page,
      toolId: drawn.toolId,
      center: rect.center,
      radius: rect.width / 2,
    )..lineStyle = drawn.lineStyle;
  }

  /// Grows and shrinks around its middle, keeping its proportions.
  @override
  GnOval dragged(Offset from, Offset to) {
    final start = (from - rect.center).distance;
    if (start < 1) return this;
    final factor = (to - rect.center).distance / start;
    final box = Rect.fromCenter(
      center: rect.center,
      width: rect.width * factor,
      height: rect.height * factor,
    );
    return box.shortestSide < _thinnest ? this : GnOval(box);
  }
}

/// Triangles, rhombuses and other figures with few corners.
class GnPolygon extends GnFigure {
  const new(this.corners);

  final List<Offset> corners;

  @override
  List<Offset> get outline => pointsThrough([...corners, corners.first]);

  @override
  GnPolygon dragged(Offset from, Offset to) {
    final box = _boundsOf(corners);
    final (corner, anchor) = _grabbed(box, from);
    final next = corner + (to - from);
    if (Rect.fromPoints(anchor, next).shortestSide < _thinnest) return this;
    final x = (next.dx - anchor.dx) / (corner.dx - anchor.dx);
    final y = (next.dy - anchor.dy) / (corner.dy - anchor.dy);
    return GnPolygon([
      for (final point in corners)
        anchor + Offset((point.dx - anchor.dx) * x, (point.dy - anchor.dy) * y),
    ]);
  }
}

/// What [drawn] looks like, or null if it is no figure.
///
/// Drawings below [minLine] or [minShape] are left alone. With [strict], only
/// what follows the figure closely counts.
GnFigure? recognizeFigure(
  List<Offset> drawn, {
  required double minLine,
  required double minShape,
  bool strict = false,
  bool linesOnly = false,
}) {
  if (drawn.length < 2) return null;
  final points = _evenly(drawn);
  if (points.length < 2) return null;
  final box = _boundsOf(points);
  if (box.longestSide < min(minLine, minShape)) return null;

  var length = 0.0;
  for (var i = 1; i < points.length; i++) {
    length += (points[i] - points[i - 1]).distance;
  }
  final from = points.first, to = points.last;
  final gap = (to - from).distance;

  // open: only a straight line
  if (gap > length * 0.2) {
    // going back and forth along a line is not a line
    if (gap < minLine || length > gap * 1.25) return null;
    final tolerance = strict ? max(4.0, gap * 0.04) : max(6.0, gap * 0.07);
    final straight = points.every(
      (point) => _distanceToSegment(point, from, to) <= tolerance,
    );
    return straight ? GnLine(from, to) : null;
  }

  if (linesOnly) return null;
  if (box.longestSide < minShape || box.shortestSide < minShape / 2) {
    return null;
  }
  return _closedFigure(points, strict: strict);
}

GnFigure? _closedFigure(List<Offset> points, {required bool strict}) {
  // Hand-drawn figures come out a bit tilted: find the angle that levels them.
  final hull = _convexHull(points);
  var angle = 0.0, smallest = double.infinity;
  for (var degrees = -20; degrees <= 20; degrees++) {
    final candidate = degrees * pi / 180;
    final bounds = _boundsOf([for (final p in hull) _turn(p, candidate)]);
    final area = bounds.width * bounds.height;
    if (area < smallest) {
      smallest = area;
      angle = candidate;
    }
  }
  final level = [for (final point in points) _turn(point, angle)];
  final bounds = _boundsOf(level);
  if (bounds.shortestSide <= 0) return null;

  // how much of its box it fills tells rectangles (1) from ellipses (0.79)
  // and these from triangles and rhombuses (0.5)
  final fill = _area(hull) / (bounds.width * bounds.height);
  final sides = _sides(level, bounds);
  final rectError = _rectError(level, sides) / bounds.shortestSide;
  final ellipseError = _ellipseError(level, bounds);

  final rectLike =
      rectError < (strict ? 0.045 : 0.06) &&
      (fill >= 0.825 && rectError < ellipseError ||
          fill >= 0.8 && rectError < ellipseError / 2);
  if (rectLike) {
    final box = _centeredAt(_turn(sides.center, -angle), sides);
    return GnBox(_squared(box, 0.15));
  }
  if (fill >= 0.72 && fill < 0.88 && ellipseError < (strict ? 0.05 : 0.08)) {
    final oval = _centeredAt(_turn(bounds.center, -angle), bounds);
    return GnOval(_squared(oval, 0.15));
  }

  final diagonal = bounds.size.bottomRight(.zero).distance;
  final corners = _corners(points, diagonal);
  if (corners.length != 3 && corners.length != 4) return null;
  // a scribble can have few corners too
  if (_polygonError(points, corners) > diagonal * (strict ? 0.025 : 0.06)) {
    return null;
  }
  return GnPolygon(corners);
}

/// The samples spaced out, so that a pen resting on a spot counts only once.
List<Offset> _evenly(List<Offset> drawn) {
  final diagonal = _boundsOf(drawn).size.bottomRight(.zero).distance;
  final rest = max(6.0, diagonal * 0.03);
  // the pen stays where it stopped while it is held
  var end = drawn.length - 1;
  while (end > 0 && (drawn[end - 1] - drawn.last).distance <= rest) {
    end--;
  }
  final spacing = max(3.0, diagonal / 90);
  final points = [drawn.first];
  for (var i = 1; i < end; i++) {
    if ((drawn[i] - points.last).distance >= spacing) points.add(drawn[i]);
  }
  if (points.length > 1 && (points.last - drawn.last).distance < spacing) {
    points.removeLast();
  }
  return points..add(drawn.last);
}

Rect _boundsOf(List<Offset> points) {
  var rect = points.first & Size.zero;
  for (final point in points) {
    rect = rect.expandToInclude(point & Size.zero);
  }
  return rect;
}

Rect _centeredAt(Offset center, Rect size) =>
    Rect.fromCenter(center: center, width: size.width, height: size.height);

/// [rect] made square if its sides differ less than [tolerance] of the longest.
Rect _squared(Rect rect, double tolerance) {
  if ((rect.width - rect.height).abs() > rect.longestSide * tolerance) {
    return rect;
  }
  final side = (rect.width + rect.height) / 2;
  return Rect.fromCenter(center: rect.center, width: side, height: side);
}

Offset _turn(Offset point, double angle) => Offset(
  point.dx * cos(angle) - point.dy * sin(angle),
  point.dx * sin(angle) + point.dy * cos(angle),
);

List<Offset> _convexHull(List<Offset> points) {
  final sorted = [
    ...points,
  ]..sort((a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy));
  double cross(Offset o, Offset a, Offset b) =>
      (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
  List<Offset> half(Iterable<Offset> run) {
    final chain = <Offset>[];
    for (final point in run) {
      while (chain.length >= 2 &&
          cross(chain[chain.length - 2], chain.last, point) <= 0) {
        chain.removeLast();
      }
      chain.add(point);
    }
    return chain..removeLast();
  }

  return [...half(sorted), ...half(sorted.reversed)];
}

double _area(List<Offset> polygon) {
  var area = 0.0;
  for (var i = 0; i < polygon.length; i++) {
    final a = polygon[i], b = polygon[(i + 1) % polygon.length];
    area += a.dx * b.dy - b.dx * a.dy;
  }
  return area.abs() / 2;
}

/// Where the four sides of a rectangle were drawn: the middle value of the
/// samples of the middle of each side, which hooks and cut corners don't move.
Rect _sides(List<Offset> points, Rect bounds) {
  double side({required bool upright, required double edge}) {
    final near = [
      for (final p in points)
        if (((upright ? p.dx : p.dy) - edge).abs() <
                (upright ? bounds.width : bounds.height) * 0.2 &&
            ((upright ? p.dy - bounds.center.dy : p.dx - bounds.center.dx))
                    .abs() <
                (upright ? bounds.height : bounds.width) * 0.3)
          upright ? p.dx : p.dy,
    ]..sort();
    return near.isEmpty ? edge : near[near.length ~/ 2];
  }

  return Rect.fromLTRB(
    side(upright: true, edge: bounds.left),
    side(upright: false, edge: bounds.top),
    side(upright: true, edge: bounds.right),
    side(upright: false, edge: bounds.bottom),
  );
}

/// How far the points are from the sides of [rect], on average.
double _rectError(List<Offset> points, Rect rect) {
  var total = 0.0;
  for (final p in points) {
    final outside = Offset(
      max(max(rect.left - p.dx, 0), p.dx - rect.right),
      max(max(rect.top - p.dy, 0), p.dy - rect.bottom),
    );
    total += outside == .zero
        ? [
            p.dx - rect.left,
            rect.right - p.dx,
            p.dy - rect.top,
            rect.bottom - p.dy,
          ].reduce(min)
        : outside.distance;
  }
  return total / points.length;
}

/// How far the points are from the ellipse that fills [box], on average,
/// as a part of its size.
double _ellipseError(List<Offset> points, Rect box) {
  var total = 0.0;
  for (final point in points) {
    final x = (point.dx - box.center.dx) / (box.width / 2);
    final y = (point.dy - box.center.dy) / (box.height / 2);
    total += (sqrt(x * x + y * y) - 1).abs();
  }
  return total / points.length / 2;
}

double _distanceToSegment(Offset point, Offset a, Offset b) {
  final along = b - a, to = point - a;
  final squared = along.distanceSquared;
  if (squared == 0) return to.distance;
  final t = ((to.dx * along.dx + to.dy * along.dy) / squared).clamp(0.0, 1.0);
  return (point - (a + along * t)).distance;
}

/// How far the points are from the sides of the polygon, on average.
double _polygonError(List<Offset> points, List<Offset> corners) {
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

/// The corners of a closed drawing (Douglas-Peucker).
List<Offset> _corners(List<Offset> points, double diagonal) {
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
