import 'dart:math';
import 'dart:ui';

/// Drawings as a hand makes them: not level, not closed exactly, wobbly,
/// with corners cut and the small hook of the pen landing.
class HandDrawn {
  new(int seed) : _random = Random(seed);

  final Random _random;

  double between(double from, double to) =>
      from + _random.nextDouble() * (to - from);

  double _around(double most) => between(-most, most);

  /// Smooth wobble, as the hand drifts, plus the tremble of the pen.
  List<Offset> _shake(List<Offset> points, double size) {
    final phaseX = between(0, 6), phaseY = between(0, 6);
    final wobble = size * between(0.008, 0.03);
    return [
      for (final (i, point) in points.indexed)
        point +
            Offset(
              wobble * sin(phaseX + i / points.length * 14) + _around(1),
              wobble * sin(phaseY + i / points.length * 11) + _around(1),
            ),
    ];
  }

  List<Offset> _turn(List<Offset> points, Offset center, double angle) => [
    for (final point in points)
      center +
          Offset.fromDirection(
            (point - center).direction + angle,
            (point - center).distance,
          ),
  ];

  /// The pen often lands or leaves with a little tail, and stays where it
  /// stopped while held.
  List<Offset> _ends(List<Offset> points, double size) {
    final hook = Offset(_around(size * 0.06), _around(size * 0.06));
    final last = points.last;
    return [
      points.first + hook,
      ...points,
      // a stylus sends a hundred or more samples while it rests
      for (var i = 0; i < 120; i++) last + Offset(_around(1.2), _around(1.2)),
    ];
  }

  /// [width] by [height] round shape, drawn from anywhere, either way,
  /// stopping a bit short of the start or going past it.
  List<Offset> ellipse(double width, double height, {double tilt = 0.25}) {
    final start = between(0, 2 * pi);
    final sweep = (_random.nextBool() ? 1 : -1) * between(2 * pi - 0.6, 7.2);
    // bumps, as nobody keeps the radius
    final bumps = between(0, 6), depth = between(0.01, 0.07);
    final drift = between(-0.06, 0.06);
    final points = [
      for (var i = 0; i <= 70; i++)
        () {
          final t = i / 70, angle = start + sweep * t;
          final r = 1 + depth * sin(bumps + 3 * angle) + drift * t;
          return Offset(
            width / 2 * r * cos(angle),
            height / 2 * r * sin(angle),
          );
        }(),
    ];
    final size = max(width, height);
    return _ends(
      _shake(_turn(points, .zero, _around(tilt)), size),
      size,
    ).map((p) => p + const Offset(300, 300)).toList();
  }

  /// [width] by [height] box, a bit tilted and skewed, sides bowed, starting
  /// at a corner or along a side.
  List<Offset> box(double width, double height, {double tilt = 0.14}) {
    final skew = min(width, height) * 0.09;
    Offset near(double x, double y) =>
        Offset(x + _around(skew), y + _around(skew));
    var corners = [
      near(0, 0),
      near(width, 0),
      near(width, height),
      near(0, height),
    ];
    final first = _random.nextInt(4);
    corners = [...corners.skip(first), ...corners.take(first)];
    if (_random.nextBool()) corners = corners.reversed.toList();
    // where along the first side it starts
    final along = _random.nextBool() ? 0.0 : between(0.2, 0.8);
    final from = Offset.lerp(corners[0], corners[1], along)!;
    final way = [from, ...corners.skip(1), corners[0], from];
    // short of the start, or past it
    way.last = Offset.lerp(corners[0], from, between(0.8, 1.15))!;
    final points = <Offset>[];
    for (var i = 1; i < way.length; i++) {
      final a = way[i - 1], b = way[i];
      final side = b - a;
      if (side.distance < 1) continue;
      final normal = Offset(-side.dy, side.dx) / side.distance;
      final bow = side.distance * _around(0.04);
      final steps = max(2, (side.distance / 6).round());
      // corners are cut a little
      final cut = i == 1 ? 0.0 : min(0.45, between(0, 8) / side.distance);
      for (var s = 0; s <= steps; s++) {
        final t = cut + (1 - cut) * s / steps;
        points.add(a + side * t + normal * (bow * sin(pi * t)));
      }
    }
    final size = max(width, height);
    return _ends(
      _shake(_turn(points, Offset(width / 2, height / 2), _around(tilt)), size),
      size,
    ).map((p) => p + const Offset(100, 100)).toList();
  }
}
