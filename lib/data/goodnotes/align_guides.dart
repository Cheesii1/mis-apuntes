import 'dart:ui';

/// Where to move a box so that it lines up, and the lines that show what it
/// lined up with: [vertical] ones by their x, [horizontal] ones by their y.
typedef GnAlignment = ({
  Offset nudge,
  List<double> vertical,
  List<double> horizontal,
});

/// Lines [moving] up with the middle and edges of a page of [size], and with
/// the middle and edges of [others], when it is within [reach] of them.
GnAlignment gnAlign(
  Rect moving,
  List<Rect> others,
  Size size, {
  double reach = 10,
}) {
  (double, double?) along(List<double> mine, List<double> theirs) {
    var nudge = 0.0;
    double? line;
    var closest = reach;
    for (final target in theirs) {
      for (final own in mine) {
        final away = (target - own).abs();
        if (away > closest) continue;
        // the first of equals wins: the page before what is on it
        if (line != null && away == closest) continue;
        closest = away;
        nudge = target - own;
        line = target;
      }
    }
    return (nudge, line);
  }

  final (dx, x) = along(
    [moving.center.dx, moving.left, moving.right],
    [
      size.width / 2,
      0,
      size.width,
      for (final other in others) ...[other.center.dx, other.left, other.right],
    ],
  );
  final (dy, y) = along(
    [moving.center.dy, moving.top, moving.bottom],
    [
      size.height / 2,
      0,
      size.height,
      for (final other in others) ...[other.center.dy, other.top, other.bottom],
    ],
  );
  return (nudge: Offset(dx, dy), vertical: [?x], horizontal: [?y]);
}
