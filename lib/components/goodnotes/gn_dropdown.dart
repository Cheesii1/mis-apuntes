import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_chrome.dart';

/// A Goodnotes-like menu that hangs from the button that opened it.
///
/// [anchor] is the context of that button. The menu closes when something
/// is popped with it, or when the page around it is tapped.
Future<T?> showGnDropdown<T>(
  BuildContext anchor, {
  required WidgetBuilder builder,
  double width = 320,
}) {
  final overlay =
      Navigator.of(
            anchor,
            rootNavigator: true,
          ).overlay!.context.findRenderObject()!
          as RenderBox;
  final box = anchor.findRenderObject()! as RenderBox;
  final button = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;

  return showDialog<T>(
    context: anchor,
    barrierColor: Colors.black12,
    useSafeArea: false,
    builder: (context) => CustomSingleChildLayout(
      delegate: _Hanging(
        button,
        width,
        // above the on-screen keyboard
        MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: GnDark(
        child: Builder(
          builder: (context) {
            final colors = ColorScheme.of(context);
            return Material(
              key: const Key('gn-dropdown'),
              color: colors.surface,
              elevation: 8,
              shadowColor: Colors.black45,
              clipBehavior: .antiAlias,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: colors.outlineVariant),
                borderRadius: const .all(.circular(14)),
              ),
              child: SingleChildScrollView(
                padding: const .symmetric(vertical: 8),
                child: Builder(builder: builder),
              ),
            );
          },
        ),
      ),
    ),
  );
}

/// Places the menu below [button], as far under it as the screen allows.
class const _Hanging(
  final Rect button,
  final double width,
  final double keyboard,
) extends SingleChildLayoutDelegate {
  static const margin = 8.0, gap = 4.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final menuWidth = min(width, constraints.maxWidth - 2 * margin);
    return BoxConstraints(
      minWidth: menuWidth,
      maxWidth: menuWidth,
      maxHeight: max(
        120.0,
        constraints.maxHeight - keyboard - button.bottom - gap - margin,
      ),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    // centered under the button, without leaving the screen
    final rightmost = max(margin, size.width - childSize.width - margin);
    final left = (button.center.dx - childSize.width / 2).clamp(
      margin,
      rightmost,
    );
    return Offset(left, button.bottom + gap);
  }

  @override
  bool shouldRelayout(_Hanging old) =>
      button != old.button || width != old.width || keyboard != old.keyboard;
}

/// The name at the top of a menu.
class GnMenuTitle extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .fromLTRB(16, 8, 16, 8),
    child: Text(
      text,
      textAlign: .center,
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );
}

/// A small heading over a group of items.
class GnMenuSection extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .fromLTRB(16, 12, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: ColorScheme.of(context).onSurfaceVariant),
    ),
  );
}

/// One thing a menu does.
class GnMenuItem extends StatelessWidget {
  const new({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.destructive = false,
  });

  final IconData icon;

  final String label;
  final String? subtitle, trailing;
  final VoidCallback? onTap;

  /// Whether this throws something away, so it is written in red.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final color = destructive ? colors.error : null;
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.standard,
      enabled: onTap != null,
      leading: Icon(
        icon,
        color: onTap == null
            ? (color ?? colors.onSurface).withValues(alpha: 0.4)
            : color ?? colors.onSurface,
      ),
      textColor: color,
      title: Text(label, style: const TextStyle(fontSize: 15)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: trailing == null ? null : Text(trailing!),
      onTap: onTap,
    );
  }
}
