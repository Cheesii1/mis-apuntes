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
    return Semantics(
      button: true,
      toggled: lock,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: () => setLock(!lock),
          // a finger-sized area around a smaller key, to cover less paper
          behavior: .opaque,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                padding: const .only(bottom: 3),
                decoration: ShapeDecoration(
                  color: lock ? ink : gnSoftInk(colorScheme, ink),
                  shape: GnKeyBorder(
                    lipColor: gnLipInk(colorScheme, ink, solid: lock),
                    lip: lock ? 3 : 2,
                    borderRadius: const .all(.circular(10)),
                  ),
                ),
                child: IconTheme.merge(
                  data: IconThemeData(color: content, size: 20, fill: 1),
                  child: Center(
                    child:
                        child ??
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Icon(icon, key: ValueKey(icon)),
                        ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
