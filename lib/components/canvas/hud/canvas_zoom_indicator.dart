import 'package:material_ui/material_ui.dart' hide TransformationController;
import 'package:saber/components/goodnotes/gn_chrome.dart';

class CanvasZoomIndicator extends StatelessWidget {
  const new({super.key, required this.scale, required this.resetZoom});

  final double scale;
  final VoidCallback? resetZoom;

  @override
  Widget build(BuildContext context) => GnDark(
    child: Builder(
      builder: (context) {
        final colors = ColorScheme.of(context);
        return Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.outlineVariant),
            borderRadius: const .all(.circular(12)),
          ),
          child: InkWell(
            onTap: resetZoom,
            borderRadius: const .all(.circular(12)),
            child: Container(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
              padding: const .symmetric(horizontal: 9, vertical: 10),
              child: Text(
                '${scale.toStringAsFixed(1)}x',
                style: TextStyle(color: colors.onSurface, fontWeight: .w600),
              ),
            ),
          ),
        );
      },
    ),
  );
}
