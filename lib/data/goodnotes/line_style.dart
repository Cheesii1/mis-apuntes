import 'dart:math';
import 'dart:ui';

/// Whether a line is drawn whole, in dashes or in dots.
enum GnLineStyle {
  solid('Sólida'),
  dashed('Discontinua'),
  dotted('Punteada');

  const GnLineStyle(this.label);

  final String label;

  static GnLineStyle parse(Object? name) => values.asNameMap()[name] ?? solid;
}

/// The dashes or dots of a line of thickness [width] drawn along [line],
/// as shapes to fill. They all turn the same way, so where two of them
/// overlap they merge.
///
/// A [closed] line gets a whole number of dashes all around. A [finished]
/// open line starts and ends with ink.
List<List<Offset>> gnDashes(
  List<Offset> line,
  double width,
  GnLineStyle style, {
  bool closed = false,
  bool finished = true,
}) {
  final points = <Offset>[];
  final along = <double>[]; // how far from the start each point is
  for (final point in line) {
    if (!point.isFinite) continue;
    if (points.isNotEmpty && point == points.last) continue;
    along.add(points.isEmpty ? 0 : along.last + (point - points.last).distance);
    points.add(point);
  }
  if (points.isEmpty) return const [];
  final length = along.last;
  final radius = width / 2;

  // the round ends make each dash look `width` longer than `on`
  var on = style == .dotted ? 0.0 : max(3.5 * width, 14.0) - width;
  var off = style == .dotted
      ? width + max(1.2 * width, 5.0)
      : max(2 * width, 8.0) + width;
  var count = (length / (on + off)).floor() + 1;
  if (closed) {
    count = max(1, (length / (on + off)).round());
    final scale = length / (count * (on + off));
    on *= scale;
    off *= scale;
  } else if (finished) {
    count = max(1, ((length + off) / (on + off)).round());
    final used = count * on + (count - 1) * off;
    if (used > 0) {
      on *= length / used;
      off *= length / used;
    }
  }

  var next = 1;
  Offset at(double distance) {
    if (points.length == 1) return points.first;
    while (next < points.length - 1 && along[next] < distance) {
      next++;
    }
    final from = along[next - 1], to = along[next];
    return Offset.lerp(
      points[next - 1],
      points[next],
      ((distance - from) / (to - from)).clamp(0, 1),
    )!;
  }

  List<Offset> arc(Offset centre, double from, double sweep, int steps) => [
    for (var i = 0; i <= steps; i++)
      centre + Offset.fromDirection(from + sweep * i / steps, radius),
  ];

  final dashes = <List<Offset>>[];
  for (var i = 0; i < count; i++) {
    final start = min(i * (on + off), length);
    final end = min(start + on, length);
    var previous = at(start);
    if (end - start < 0.1) {
      dashes.add(arc(previous, 0, 2 * pi, 12));
      continue;
    }
    final through = <Offset>[];
    for (var p = next; p < points.length && along[p] < end; p++) {
      if (along[p] > start) through.add(points[p]);
    }
    through.add(at(end));
    for (final point in through) {
      if (point == previous) continue;
      final angle = (point - previous).direction;
      dashes.add([
        ...arc(point, angle - pi / 2, pi, 6),
        ...arc(previous, angle + pi / 2, pi, 6),
      ]);
      previous = point;
    }
  }
  return dashes;
}
