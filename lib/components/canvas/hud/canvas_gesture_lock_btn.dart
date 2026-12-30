import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_chrome.dart';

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
  Widget build(BuildContext context) => GnDark(child: Builder(builder: _key));

  Widget _key(BuildContext context) {
    final colors = ColorScheme.of(context);
    return Semantics(
      button: true,
      toggled: lock,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: () => setLock(!lock),
          // a finger-sized area around a smaller button, to cover less paper
          behavior: .opaque,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                // turned on, it is the other way round: light with dark icon
                decoration: BoxDecoration(
                  color: lock ? colors.onSurface : colors.surface,
                  border: Border.all(color: colors.outlineVariant),
                  borderRadius: const .all(.circular(12)),
                ),
                child: IconTheme.merge(
                  data: IconThemeData(
                    color: lock ? colors.surface : colors.onSurface,
                    size: 20,
                    fill: 0,
                  ),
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
