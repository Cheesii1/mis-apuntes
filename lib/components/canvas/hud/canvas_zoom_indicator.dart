import 'package:material_ui/material_ui.dart' hide TransformationController;
import 'package:saber/components/goodnotes/gn_style.dart';

class CanvasZoomIndicator extends StatelessWidget {
  const new({super.key, required this.scale, required this.resetZoom});

  final double scale;
  final VoidCallback? resetZoom;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final ink = GnInk.slate.of(colorScheme);
    return InkWell(
      onTap: resetZoom,
      child: Container(
        decoration: ShapeDecoration(
          color: gnSoftInk(colorScheme, ink),
          shape: GnKeyBorder(
            lipColor: gnLipInk(colorScheme, ink),
            lip: 2,
            borderRadius: const .all(.circular(10)),
          ),
        ),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
        padding: const .fromLTRB(9, 10, 9, 12),
        child: Text(
          '${scale.toStringAsFixed(1)}x',
          style: TextStyle(color: colorScheme.onSurface, fontWeight: .w700),
        ),
      ),
    );
  }
}
