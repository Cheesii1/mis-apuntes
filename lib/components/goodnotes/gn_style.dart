import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_chrome.dart';
import 'package:saber/data/prefs.dart';

/// Colors shared by the app's bars and menus. Everything else comes from the
/// [ColorScheme] in use.
abstract class GnColors {
  static const blue = Color(0xFF2456E6);

  /// The desk the pages lie on: dark, so that the paper stands out.
  static Color desk(ColorScheme colors) => colors.brightness == .light
      ? const Color(0xFF1C1D20)
      : const Color(0xFF0F1011);

  /// The color of the bar on top: the accent picked in settings, or blue.
  static Color get bar {
    final accent = stows.accentColor.value;
    return accent == null || accent.a == 0 ? blue : accent.withValues(alpha: 1);
  }

  /// What can be read on top of [color].
  static Color on(Color color) =>
      color.computeLuminance() > 0.25 ? const Color(0xFF14161A) : Colors.white;
}

/// The look of every icon button: just the icon, and a soft rounded square
/// behind the one in use.
ButtonStyle gnIconStyle(ColorScheme colors) {
  Color content(Set<WidgetState> states) =>
      states.contains(WidgetState.disabled)
      ? colors.onSurface.withValues(alpha: 0.35)
      : states.contains(WidgetState.selected)
      ? colors.onPrimaryContainer
      : colors.onSurface;

  return ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith(content),
    iconColor: WidgetStateProperty.resolveWith(content),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? colors.primaryContainer
          : Colors.transparent,
    ),
    overlayColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.pressed)
          ? colors.onSurface.withValues(alpha: 0.16)
          : states.contains(WidgetState.hovered)
          ? colors.onSurface.withValues(alpha: 0.08)
          : Colors.transparent,
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: colors.onSurface, width: 2)
          : BorderSide.none,
    ),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: .all(.circular(12))),
    ),
    elevation: const WidgetStatePropertyAll(0),
    iconSize: const WidgetStatePropertyAll(24),
  );
}

/// A button of the bars: an icon, named by its tooltip.
class GnButton extends StatelessWidget {
  const new({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.mark,
    this.width = 44,
  });

  final Widget icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;

  /// The ink this button writes with, shown as a small stroke under the icon.
  final Color? mark;

  final double width;

  static const height = 44.0;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final size = Size(width, height);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      isSelected: selected,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        fixedSize: WidgetStatePropertyAll(size),
        minimumSize: WidgetStatePropertyAll(size),
        // the Linux theme caps icon buttons below this
        maximumSize: WidgetStatePropertyAll(size),
        tapTargetSize: .shrinkWrap,
        // desktops default to a denser layout, which fights the fixed size
        visualDensity: VisualDensity.standard,
      ),
      icon: Column(
        mainAxisSize: .min,
        children: [
          icon,
          if (mark case final mark?)
            Container(
              key: const Key('gn-ink-mark'),
              width: 18,
              height: 4,
              decoration: BoxDecoration(
                color: mark.withValues(alpha: 1),
                borderRadius: const .all(.circular(2)),
                // black ink still shows on a dark bar, white on a light one
                border: Border.all(
                  color: selected
                      ? colors.primaryContainer
                      : colors.onSurface.withValues(alpha: 0.5),
                  width: 0.8,
                ),
              ),
            ),
        ],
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

/// A dark rounded box for buttons, floating or set into the bar.
class GnPill extends StatelessWidget {
  const new({super.key, required this.child, this.elevation = 4});

  final Widget child;
  final double elevation;

  @override
  Widget build(BuildContext context) => GnDark(
    child: Builder(
      builder: (context) {
        final colors = ColorScheme.of(context);
        return Material(
          color: colors.surface,
          elevation: elevation,
          shadowColor: Colors.black38,
          clipBehavior: .antiAlias,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.outlineVariant),
            borderRadius: const .all(.circular(14)),
          ),
          child: Padding(
            padding: const .symmetric(horizontal: 4, vertical: 3),
            child: child,
          ),
        );
      },
    ),
  );
}
