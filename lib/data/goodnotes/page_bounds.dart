/// Keeps the ink on the paper.
library;

import 'dart:math';
import 'dart:ui';

/// Whether [point] is on a page of [size], its edges included.
bool gnOnPage(Offset point, Size size) =>
    point.dx >= 0 &&
    point.dy >= 0 &&
    point.dx <= size.width &&
    point.dy <= size.height;

/// The nearest point of the page to [point].
Offset gnClampToPage(Offset point, Size size) => Offset(
  point.dx.clamp(0, size.width).toDouble(),
  point.dy.clamp(0, size.height).toDouble(),
);

/// Where the way from [inside], on the page, to [outside] leaves the page.
Offset gnPageEdge(Offset inside, Offset outside, Size size) {
  final way = outside - inside;
  var along = 1.0;
  void limit(double from, double step, double end) {
    if (step == 0) return;
    if (from + step < 0) along = min(along, -from / step);
    if (from + step > end) along = min(along, (end - from) / step);
  }

  limit(inside.dx, way.dx, size.width);
  limit(inside.dy, way.dy, size.height);
  return gnClampToPage(inside + way * along, size);
}
