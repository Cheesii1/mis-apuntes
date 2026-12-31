import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/data/extensions/matrix4_extensions.dart';
import 'package:saber/i18n/strings.g.dart';

/// How big the page is shown, always at hand, with the lock that keeps it so.
/// Tapping the number goes back to 100 %.
class GnZoomPill extends StatelessWidget {
  const new({
    super.key,
    required this.controller,
    required this.locked,
    required this.setLock,
    required this.resetZoom,
  });

  final TransformationController controller;
  final bool locked;
  final ValueChanged<bool> setLock;
  final VoidCallback? resetZoom;

  @override
  Widget build(BuildContext context) => GnPill(
    child: Row(
      mainAxisSize: .min,
      children: [
        AnimatedBuilder(
          animation: controller,
          builder: (context, _) => TextButton(
            key: const Key('gn-zoom-percent'),
            onPressed: resetZoom,
            child: Text('${(controller.value.approxScale * 100).round()}%'),
          ),
        ),
        IconButton(
          key: const Key('gn-zoom-lock'),
          tooltip: locked ? t.editor.hud.unlockZoom : t.editor.hud.lockZoom,
          isSelected: locked,
          onPressed: () => setLock(!locked),
          icon: Icon(
            locked ? Symbols.lock_rounded : Symbols.lock_open_rounded,
            size: 20,
          ),
        ),
      ],
    ),
  );
}
