import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/i18n/strings.g.dart';

/// Shows the settings of the pen: its type, the stabilization of the line
/// and "draw and hold". Returns the other pen that was picked, if any.
Future<Pen?> showGnPenPopup(BuildContext context, {required Pen pen}) =>
    showDialog<Pen>(
      context: context,
      barrierColor: Colors.black12,
      builder: (context) => Theme(
        data: gnPanelTheme(),
        child: Dialog(
          alignment: .topCenter,
          insetPadding: const .fromLTRB(16, 120, 16, 16),
          child: SizedBox(width: 380, child: GnPenPopup(pen: pen)),
        ),
      ),
    );

class GnPenPopup extends StatefulWidget {
  const new({super.key, required this.pen});

  final Pen pen;

  @override
  State<GnPenPopup> createState() => _GnPenPopupState();
}

class _GnPenPopupState extends State<GnPenPopup> {
  Widget _type({
    required String name,
    required String label,
    required Object icon,
    required bool selected,
    required Pen Function() pen,
  }) => Expanded(
    child: InkWell(
      key: Key('gn-popup-pen-$name'),
      borderRadius: const .all(.circular(10)),
      onTap: () => Navigator.of(context).pop(selected ? null : pen()),
      child: Container(
        padding: const .symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? Colors.white12 : null,
          borderRadius: const .all(.circular(10)),
        ),
        child: Column(
          spacing: 6,
          children: [
            FaIcon(icon as FaIconData, size: 18),
            Text(
              label,
              textAlign: .center,
              maxLines: 2,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    ),
  );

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
                color: pen.color.computeLuminance() < 0.05
                    ? Colors.white
                    : pen.color,
                width: pen.options.size.clamp(2, 24),
              ),
            ),
          ),
          Row(
            children: [
              _type(
                name: 'fountain',
                label: t.editor.pens.fountainPen,
                icon: Pen.fountainPenIcon,
                selected: pen.icon == Pen.fountainPenIcon,
                pen: Pen.fountainPen,
              ),
              _type(
                name: 'ballpoint',
                label: t.editor.pens.ballpointPen,
                icon: Pen.ballpointPenIcon,
                selected: pen.icon == Pen.ballpointPenIcon,
                pen: Pen.ballpointPen,
              ),
              _type(
                name: 'pencil',
                label: t.editor.pens.pencil,
                icon: Pencil.pencilIcon,
                selected: pen is Pencil,
                pen: () => Pencil.currentPencil,
              ),
              _type(
                name: 'highlighter',
                label: t.editor.pens.highlighter,
                icon: Highlighter.highlighterIcon,
                selected: pen is Highlighter,
                pen: () => Highlighter.currentHighlighter,
              ),
            ],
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
        ],
      ),
    );
  }
}

/// A sample line with the color and thickness of the pen.
class const _PreviewPainter({
  required final Color color,
  required final double width,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.15, h * 0.55)
        ..cubicTo(w * 0.35, h * 1.05, w * 0.55, -h * 0.05, w * 0.85, h * 0.45),
      Paint()
        ..color = color
        ..style = .stroke
        ..strokeCap = .round
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_PreviewPainter oldDelegate) =>
      color != oldDelegate.color || width != oldDelegate.width;
}
