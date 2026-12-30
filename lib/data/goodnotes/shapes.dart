import 'dart:math';
import 'dart:ui';

/// The shapes of the shapes menu.
enum GnShape {
  square('Rectángulo'),
  circle('Círculo'),
  triangle('Triángulo'),
  diamond('Rombo'),
  rounded('Rectángulo redondeado'),
  arrow('Flecha');

  const GnShape(this.label);

  final String label;
}

/// The points of the line that draws [shape] dragged from [start] to [end].
List<Offset> shapeOutline(GnShape shape, Offset start, Offset end) {
  final box = Rect.fromPoints(start, end);
  switch (shape) {
    case .square:
      return pointsThrough([
        box.topLeft,
        box.topRight,
        box.bottomRight,
        box.bottomLeft,
        box.topLeft,
      ]);
    case .triangle:
      return pointsThrough([
        box.topCenter,
        box.bottomRight,
        box.bottomLeft,
        box.topCenter,
      ]);
    case .diamond:
      return pointsThrough([
        box.topCenter,
        box.centerRight,
        box.bottomCenter,
        box.centerLeft,
        box.topCenter,
      ]);
    case .circle:
      return _arc(box.center, box.width / 2, box.height / 2, 0, 2 * pi, 72)
        ..last = box.centerRight;
    case .rounded:
      final r = box.shortestSide * 0.2;
      List<Offset> corner(double x, double y, double from) =>
          _arc(Offset(x, y), r, r, from, pi / 2, 8);
      final points = pointsThrough([
        ...corner(box.right - r, box.top + r, -pi / 2),
        ...corner(box.right - r, box.bottom - r, 0),
        ...corner(box.left + r, box.bottom - r, pi / 2),
        ...corner(box.left + r, box.top + r, pi),
      ]);
      return [...points, points.first];
    case .arrow:
      final angle = (end - start).direction;
      final head = min(40.0, (end - start).distance * 0.3);
      Offset side(double turn) =>
          end - Offset.fromDirection(angle + turn, head);
      return pointsThrough([start, end, side(0.45), end, side(-0.45)]);
  }
}

List<Offset> _arc(
  Offset center,
  double rx,
  double ry,
  double from,
  double sweep,
  int steps,
) => [
  for (var i = 0; i <= steps; i++)
    center +
        Offset(
          rx * cos(from + sweep * i / steps),
          ry * sin(from + sweep * i / steps),
        ),
];

/// Straight lines through [corners], with points every few units
/// so the eraser and the lasso can work on any part of them.
List<Offset> pointsThrough(List<Offset> corners) {
  const spacing = 8.0;
  final points = [corners.first];
  for (var i = 1; i < corners.length; i++) {
    final from = corners[i - 1], to = corners[i];
    final steps = max(1, ((to - from).distance / spacing).ceil());
    for (var s = 1; s < steps; s++) {
      points.add(Offset.lerp(from, to, s / steps)!);
    }
    points.add(to);
  }
  return points;
}
