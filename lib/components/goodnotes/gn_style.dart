import 'package:material_ui/material_ui.dart';

/// Colors and small widgets shared by the editor. Everything else comes from
/// the app's [ColorScheme], so the editor is light or dark like the rest.
abstract class GnColors {
  /// The desk the pages lie on.
  static Color desk(ColorScheme colors) => colors.brightness == .light
      ? const Color(0xFFE9EBEF)
      : const Color(0xFF0F1115);
}

/// A toolbar button: tinted and with its icon filled in when [selected].
class GnButton extends StatelessWidget {
  const new({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.mark,
  });

  final Widget icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;

  /// The ink this button writes with, shown as a small stroke under the icon.
  final Color? mark;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    Widget child = IconTheme.merge(
      data: IconThemeData(fill: selected ? 1 : 0),
      child: icon,
    );
    if (mark case final mark?) {
      child = Column(
        mainAxisSize: .min,
        children: [
          child,
          Container(
            key: const Key('gn-ink-mark'),
            width: 18,
            height: 4,
            decoration: BoxDecoration(
              color: mark.withValues(alpha: 1),
              borderRadius: const .all(.circular(2)),
              // black ink still shows on a dark bar, and white on a light one
              border: Border.all(color: colors.outline, width: 0.5),
            ),
          ),
        ],
      );
    }

    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      isSelected: selected,
      icon: child,
      style: IconButton.styleFrom(
        foregroundColor: selected ? colors.primary : colors.onSurface,
        disabledForegroundColor: colors.onSurface.withValues(alpha: 0.3),
        backgroundColor: selected
            ? colors.primaryContainer
            : Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: .all(.circular(10))),
        padding: .zero,
        fixedSize: const Size.square(40),
        // the Linux theme caps icon buttons below this
        maximumSize: const Size.square(40),
        iconSize: 24,
        tapTargetSize: .shrinkWrap,
        // desktops default to a denser layout, which fights the fixed size
        visualDensity: VisualDensity.standard,
      ),
    );
  }
}

/// A short vertical line between groups of buttons.
class GnDivider extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 24,
    child: VerticalDivider(
      width: 17,
      thickness: 1,
      color: ColorScheme.of(context).outlineVariant,
    ),
  );
}

/// A rounded box floating over the page.
class GnPill extends StatelessWidget {
  const new({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return Material(
      color: colors.surface,
      elevation: 3,
      shadowColor: Colors.black38,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: const .all(.circular(14)),
      ),
      child: Padding(
        padding: const .symmetric(horizontal: 8, vertical: 4),
        child: child,
      ),
    );
  }
}
