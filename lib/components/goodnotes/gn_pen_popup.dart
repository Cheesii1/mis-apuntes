import 'package:material_ui/material_ui.dart';
import 'package:saber/data/goodnotes/line_style.dart';
import 'package:saber/data/goodnotes/pen_sizes.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';

/// Shows the settings of the pen: the stabilization of the line and "draw and
/// hold". Its kind, color and line are picked in the strip beside the tools.
Future<void> showGnPenPopup(BuildContext context, {required Pen pen}) =>
    showDialog<void>(
      context: context,
      barrierColor: Colors.black12,
      builder: (context) => Dialog(
        alignment: .topCenter,
        insetPadding: const .fromLTRB(16, 120, 16, 16),
        child: SizedBox(width: 380, child: GnPenPopup(pen: pen)),
      ),
    );

class GnPenPopup extends StatefulWidget {
  const new({super.key, required this.pen});

  final Pen pen;

  @override
  State<GnPenPopup> createState() => _GnPenPopupState();
}

class _GnPenPopupState extends State<GnPenPopup> {
  @override
  Widget build(BuildContext context) {
    final pen = widget.pen;
    final textTheme = Theme.of(context).textTheme;
    final stabilization = stows.gnStabilization.value;

    return SingleChildScrollView(
      padding: const .all(20),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          Text(pen.name, style: textTheme.titleMedium),
          SizedBox(
            height: 80,
            child: CustomPaint(
              painter: _PreviewPainter(
                // the stroke must show on the panel, whatever its color
                color: _readable(pen.color, ColorScheme.of(context)),
                width: pen.options.size.clamp(2, 24),
                style: GnPenSizes.lineStyle(pen),
              ),
            ),
          ),
          const Divider(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Estabilización del trazo',
                  style: textTheme.labelLarge,
                ),
              ),
              Text('$stabilization %', style: textTheme.labelLarge),
            ],
          ),
          Slider(
            key: const Key('gn-stabilization'),
            value: stabilization.toDouble(),
            max: 100,
            divisions: 20,
            onChanged: (value) =>
                setState(() => stows.gnStabilization.value = value.round()),
          ),
          SwitchListTile(
            key: const Key('gn-auto-shapes'),
            contentPadding: .zero,
            title: const Text('Enderezar figuras solas'),
            subtitle: const Text(
              'Las rectas, círculos y cuadrados quedan limpios al levantar el '
              'lápiz. Con Deshacer recuperas tu trazo.',
            ),
            value: stows.autoStraightenLines.value,
            onChanged: (value) =>
                setState(() => stows.autoStraightenLines.value = value),
          ),
          SwitchListTile(
            key: const Key('gn-draw-and-hold'),
            contentPadding: .zero,
            title: const Text('Dibujar y aguantar'),
            subtitle: const Text(
              'Mantén quieto el lápiz al final del trazo para que se '
              'convierta en una recta, un círculo u otra forma.',
            ),
            value: stows.gnDrawAndHold.value,
            onChanged: (value) =>
                setState(() => stows.gnDrawAndHold.value = value),
          ),
          // going back and forth is how one highlights
          if (pen.toolId != .highlighter)
            SwitchListTile(
              key: const Key('gn-scribble-erase'),
              contentPadding: .zero,
              title: const Text('Tachar para borrar'),
              subtitle: const Text(
                'Haz un garabato de ida y vuelta sobre algo escrito y se '
                'borra. Con Deshacer vuelve.',
              ),
              value: stows.gnScribbleErase.value,
              onChanged: (value) =>
                  setState(() => stows.gnScribbleErase.value = value),
            ),
        ],
      ),
    );
  }
}

/// A short line drawn whole, dashed or dotted, in the color of the text.
class const GnLineIcon(final GnLineStyle style, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(30, 16),
    painter: _PreviewPainter(
      color: IconTheme.of(context).color ?? ColorScheme.of(context).onSurface,
      width: 3,
      style: style,
      wavy: false,
    ),
  );
}

/// A sample line with the color, thickness and kind of line of the pen.
class const _PreviewPainter({
  required final Color color,
  required final double width,
  required final GnLineStyle style,
  final bool wavy = true,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final line = wavy
        ? (Path()
            ..moveTo(w * 0.15, h * 0.55)
            ..cubicTo(
              w * 0.35,
              h * 1.05,
              w * 0.55,
              -h * 0.05,
              w * 0.85,
              h * 0.45,
            ))
        : (Path()
            ..moveTo(width / 2, h / 2)
            ..lineTo(w - width / 2, h / 2));
    final paint = Paint()..color = color;

    if (style == .solid) {
      canvas.drawPath(
        line,
        paint
          ..style = .stroke
          ..strokeCap = .round
          ..strokeWidth = width,
      );
      return;
    }

    final metric = line.computeMetrics().first;
    final points = [
      for (var i = 0; i <= 60; i++)
        metric.getTangentForOffset(metric.length * i / 60)!.position,
    ];
    // the icon is too small for dashes of the real length
    final scale = wavy ? 1.0 : 0.4;
    final dashes = Path();
    for (final dash in gnDashes(
      [for (final point in points) point / scale],
      width / scale,
      style,
    )) {
      dashes.addPolygon([for (final point in dash) point * scale], true);
    }
    canvas.drawPath(dashes, paint);
  }

  @override
  bool shouldRepaint(_PreviewPainter oldDelegate) =>
      color != oldDelegate.color ||
      width != oldDelegate.width ||
      style != oldDelegate.style;
}

/// Black ink on a dark panel, or white on a light one, would be invisible.
Color _readable(Color ink, ColorScheme colors) {
  final contrast = ink.computeLuminance() - colors.surface.computeLuminance();
  return contrast.abs() < 0.08 ? colors.onSurface : ink;
}
