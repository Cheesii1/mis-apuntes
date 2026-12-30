import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Colors and small widgets shared by the editor. Everything else comes from
/// the app's [ColorScheme], so the editor is light or dark like the rest.
abstract class GnColors {
  /// The desk the pages lie on.
  static Color desk(ColorScheme colors) => colors.brightness == .light
      ? const Color(0xFFE9EBEF)
      : const Color(0xFF0F1115);
}

/// The inks of the pencil case: every kind of button keeps its own, so it can
/// be found by color before reading its name.
enum GnInk {
  blue(Color(0xFF2456E6), Color(0xFF8AA6FF)),
  pink(Color(0xFFD12F6C), Color(0xFFFF8FB7)),
  violet(Color(0xFF6B3FE0), Color(0xFFB79CFF)),
  orange(Color(0xFFC24B05), Color(0xFFFFA562)),
  green(Color(0xFF0B8050), Color(0xFF5FD39E)),
  teal(Color(0xFF087A90), Color(0xFF5CD2E3)),
  amber(Color(0xFFF2A900), Color(0xFFFFD257)),
  red(Color(0xFFD42B2B), Color(0xFFFF8A8A)),
  slate(Color(0xFF4A5672), Color(0xFFB3BDD1));

  new(this.light, this.dark);

  /// The places of the home screen, in the order they're listed.
  static const places = [blue, orange, violet, slate];

  final Color light, dark;

  Color of(ColorScheme colors) => colors.brightness == .light ? light : dark;
}

/// A key that stands out from the page: rounded, with a darker bottom edge
/// that gets thinner while it's pressed.
class GnKeyBorder extends RoundedRectangleBorder {
  const new({
    required this.lipColor,
    this.lip = 3,
    super.side,
    super.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  final Color lipColor;
  final double lip;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (lip > 0 && lipColor.a > 0) {
      final key = borderRadius.resolve(textDirection).toRRect(rect);
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRRect(key),
          Path()..addRRect(key.shift(Offset(0, -lip))),
        ),
        Paint()..color = lipColor,
      );
    }
    super.paint(canvas, rect, textDirection: textDirection);
  }

  @override
  GnKeyBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) => GnKeyBorder(
    lipColor: lipColor,
    lip: lip,
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  GnKeyBorder _lerp(GnKeyBorder a, GnKeyBorder b, double t) => GnKeyBorder(
    lipColor: Color.lerp(a.lipColor, b.lipColor, t)!,
    lip: a.lip + (b.lip - a.lip) * t,
    side: BorderSide.lerp(a.side, b.side, t),
    borderRadius: BorderRadiusGeometry.lerp(a.borderRadius, b.borderRadius, t)!,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a is GnKeyBorder ? _lerp(a, this, t) : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is GnKeyBorder ? _lerp(this, b, t) : super.lerpTo(b, t);

  @override
  bool operator ==(Object other) =>
      other is GnKeyBorder &&
      other.lipColor == lipColor &&
      other.lip == lip &&
      other.side == side &&
      other.borderRadius == borderRadius;

  @override
  int get hashCode => Object.hash(lipColor, lip, side, borderRadius);
}

/// What can be read on top of a solid [ink].
Color gnOnInk(Color ink) =>
    ink.computeLuminance() > 0.33 ? const Color(0xFF1C2333) : Colors.white;

/// The pale face of a key that isn't selected.
Color gnSoftInk(ColorScheme colors, Color ink) => Color.alphaBlend(
  ink.withValues(alpha: colors.brightness == .light ? 0.13 : 0.22),
  colors.surface,
);

/// The bottom edge of a pale key, or of a [solid] one.
Color gnLipInk(ColorScheme colors, Color ink, {bool solid = false}) => solid
    ? Color.lerp(ink, Colors.black, 0.38)!
    : Color.alphaBlend(ink.withValues(alpha: 0.32), colors.surface);

/// [ink], darkened or lightened only as far as needed to be read on [face]:
/// 3:1 is enough for an icon, text needs 4.5:1.
Color gnReadableInk(Color ink, Color face, {double contrast = 4.5}) {
  final towards = face.computeLuminance() > 0.4 ? Colors.black : Colors.white;
  var color = ink;
  for (var t = 0.05; t <= 1 && _contrast(color, face) < contrast; t += 0.05) {
    color = Color.lerp(ink, towards, t)!;
  }
  return color;
}

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// The look of every button: a key in one [ink], pale until it is [solid].
ButtonStyle gnKeyStyle(
  ColorScheme colors,
  Color ink, {
  bool solid = false,
  double radius = 12,
  double? lip,
  BorderSide side = BorderSide.none,
}) {
  final face = solid ? ink : gnSoftInk(colors, ink);
  final edge = gnLipInk(colors, ink, solid: solid);
  final content = solid ? gnOnInk(ink) : gnReadableInk(ink, face);
  final symbol = solid ? content : gnReadableInk(ink, face, contrast: 3);
  final depth = lip ?? (solid ? 3 : 2);
  final off = colors.onSurface;
  WidgetStateProperty<Color> unlessDisabled(Color normal, Color disabled) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? disabled : normal,
      );

  return ButtonStyle(
    backgroundColor: unlessDisabled(face, off.withValues(alpha: 0.06)),
    foregroundColor: unlessDisabled(content, off.withValues(alpha: 0.32)),
    iconColor: unlessDisabled(symbol, off.withValues(alpha: 0.32)),
    overlayColor: WidgetStateProperty.resolveWith((states) {
      final over = solid ? gnOnInk(ink) : ink;
      if (states.contains(WidgetState.pressed)) {
        return over.withValues(alpha: 0.18);
      }
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return over.withValues(alpha: 0.1);
      }
      return Colors.transparent;
    }),
    elevation: const WidgetStatePropertyAll(0),
    shape: WidgetStateProperty.resolveWith(
      (states) => GnKeyBorder(
        lipColor: edge,
        // pressing it sinks it
        lip: states.contains(WidgetState.disabled)
            ? 0
            : states.contains(WidgetState.pressed)
            ? 1
            : depth,
        side: states.contains(WidgetState.focused)
            ? BorderSide(color: colors.onSurface, width: 2)
            : side,
        borderRadius: .circular(radius),
      ),
    ),
  );
}

/// A toolbar button: a key in its own [ink] with its name under the icon,
/// solid when [selected].
class GnButton extends StatelessWidget {
  const new({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.ink,
    this.label,
    this.selected = false,
    this.mark,
    this.width = 48,
  });

  final Widget icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final GnInk ink;

  /// The name shown under the icon.
  final String? label;
  final bool selected;

  /// The ink this button writes with, shown as a small stroke under the icon.
  final Color? mark;

  final double width;

  static const height = 50.0, _lip = 3.0;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final color = ink.of(colors);
    final text = onPressed == null
        ? colors.onSurface.withValues(alpha: 0.32)
        : selected
        ? gnOnInk(color)
        : colors.onSurface;
    final size = Size(width, label == null ? 42 : height);

    final child = Column(
      mainAxisSize: .min,
      children: [
        IconTheme.merge(
          data: const IconThemeData(fill: 1, weight: 500),
          child: icon,
        ),
        if (mark case final mark?)
          Container(
            key: const Key('gn-ink-mark'),
            width: 20,
            height: 4,
            decoration: BoxDecoration(
              color: mark.withValues(alpha: 1),
              borderRadius: const .all(.circular(2)),
              // black ink still shows on a dark key, and white on a light one
              border: Border.all(color: colors.surface, width: 0.8),
            ),
          ),
        if (label case final label?) GnKeyName(label, color: text),
      ],
    );

    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      isSelected: selected,
      icon: child,
      style: gnKeyStyle(colors, color, solid: selected).copyWith(
        padding: const WidgetStatePropertyAll(.only(bottom: _lip)),
        fixedSize: WidgetStatePropertyAll(size),
        minimumSize: WidgetStatePropertyAll(size),
        // the Linux theme caps icon buttons below this
        maximumSize: WidgetStatePropertyAll(size),
        iconSize: const WidgetStatePropertyAll(21),
        tapTargetSize: .shrinkWrap,
        // desktops default to a denser layout, which fights the fixed size
        visualDensity: VisualDensity.standard,
      ),
    );
  }
}

/// The name under a key's icon. It follows the system text size up to what
/// fits the key, and shrinks instead of running into its neighbours.
class GnKeyName extends StatelessWidget {
  const new(this.name, {super.key, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: .scaleDown,
    child: Text(
      name,
      maxLines: 1,
      softWrap: false,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
      style: TextStyle(
        color: color,
        fontSize: 11,
        height: 1.2,
        fontWeight: .w700,
        letterSpacing: -0.2,
      ),
    ),
  );
}

/// A tinted square behind an icon, for rows that are tapped as a whole. It has
/// no bottom edge: only what can be pressed by itself is raised.
class GnIconTile extends StatelessWidget {
  const new({
    super.key,
    required this.ink,
    required this.child,
    this.selected = false,
    this.size = 36,
  });

  final GnInk ink;
  final Widget child;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final color = ink.of(colors);
    return Container(
      width: size,
      height: size,
      alignment: .center,
      decoration: BoxDecoration(
        color: selected ? color : gnSoftInk(colors, color),
        borderRadius: const .all(.circular(10)),
      ),
      child: IconTheme.merge(
        data: IconThemeData(
          color: selected
              ? gnOnInk(color)
              : gnReadableInk(color, gnSoftInk(colors, color), contrast: 3),
          size: size * 0.58,
          fill: 1,
          weight: 500,
        ),
        child: child,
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
      elevation: 4,
      shadowColor: Colors.black38,
      shape: GnKeyBorder(
        lipColor: gnLipInk(colors, colors.primary),
        lip: 4,
        borderRadius: const .all(.circular(18)),
      ),
      child: Padding(padding: const .fromLTRB(8, 6, 8, 10), child: child),
    );
  }
}
