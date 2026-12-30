import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';

class CanvasGestureLockBtn extends StatelessWidget {
  /// Either [icon] or [child] must be provided.
  /// If both are provided, [child] will be used.
  /// If [child] is provided, you are required to handle the animation.
  const new({
    super.key,
    required this.lock,
    required this.setLock,
    required this.tooltip,
    this.icon,
    this.child,
  }) : assert(icon != null || child != null);

  final bool lock;
  final ValueChanged<bool> setLock;
  final String tooltip;
  final IconData? icon;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final ink = GnInk.slate.of(colorScheme);
    final content = lock ? gnOnInk(ink) : ink;
    return GestureDetector(
      onTap: () => setLock(!lock),
      child: Container(
        decoration: ShapeDecoration(
          color: lock ? ink : gnSoftInk(colorScheme, ink),
          shape: GnKeyBorder(
            lipColor: gnLipInk(colorScheme, ink, solid: lock),
            borderRadius: const .all(.circular(10)),
          ),
        ),
        padding: const .fromLTRB(6, 5, 6, 8),
        child: Tooltip(
          message: tooltip,
          child: IconTheme.merge(
            data: IconThemeData(color: content, size: 20, fill: 1),
            child:
                child ??
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(icon, key: ValueKey(icon)),
                ),
          ),
        ),
      ),
    );
  }
}
