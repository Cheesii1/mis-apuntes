import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/theming/saber_theme.dart';
import 'package:saber/data/prefs.dart';

/// The brightness pages are shown with. It stays the app's own inside the dark
/// menus and home screens, so that paper doesn't turn black there.
class GnPaperBrightness extends InheritedTheme {
  const new({super.key, required this.brightness, required super.child});

  final Brightness brightness;

  static Brightness of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<GnPaperBrightness>()
          ?.brightness ??
      Theme.brightnessOf(context);

  @override
  Widget wrap(BuildContext context, Widget child) =>
      GnPaperBrightness(brightness: brightness, child: child);

  @override
  bool updateShouldNotify(GnPaperBrightness oldWidget) =>
      brightness != oldWidget.brightness;
}

/// Menus, floating bars and the home screens: dark whatever the app's theme.
class GnDark extends StatelessWidget {
  const new({super.key, required this.child});

  final Widget child;

  static ThemeData theme(TargetPlatform platform) =>
      _cached('dark', platform, () {
        final bar = GnColors.bar;
        return SaberTheme.paperColorScheme(bar, .dark).copyWith(
          // the kind of pen or shape in use is filled with the app's color
          primaryContainer: bar,
          onPrimaryContainer: GnColors.on(bar),
        );
      });

  @override
  Widget build(BuildContext context) {
    final data = theme(Theme.of(context).platform);
    return GnPaperBrightness(
      brightness: GnPaperBrightness.of(context),
      child: Theme(
        data: data,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: data.colorScheme.onSurface),
          child: IconTheme(data: data.iconTheme, child: child),
        ),
      ),
    );
  }
}

/// The bar on top: the color of the app, with icons that read on it.
class GnBar extends StatelessWidget {
  const new({super.key, required this.child});

  final Widget child;

  static ThemeData theme(TargetPlatform platform) => _cached(
    'bar',
    platform,
    () {
      final bar = GnColors.bar;
      final on = GnColors.on(bar);
      final dark = on == Colors.white;
      return SaberTheme.paperColorScheme(bar, dark ? .dark : .light).copyWith(
        surface: bar,
        surfaceTint: bar,
        onSurface: on,
        onSurfaceVariant: on.withValues(alpha: 0.78),
        // behind the tabs
        surfaceContainerHigh: Color.lerp(bar, Colors.black, dark ? 0.2 : 0.08),
        outlineVariant: on.withValues(alpha: 0.22),
        primary: on,
        onPrimary: bar,
        // the pale square under the tool in use
        primaryContainer: Color.alphaBlend(on.withValues(alpha: 0.85), bar),
        onPrimaryContainer: Color.lerp(
          bar,
          dark ? Colors.black : Colors.white,
          dark ? 0.45 : 0.9,
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final data = theme(Theme.of(context).platform);
    return GnPaperBrightness(
      brightness: GnPaperBrightness.of(context),
      child: Theme(
        data: data,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: data.colorScheme.onSurface),
          child: IconTheme(data: data.iconTheme, child: child),
        ),
      ),
    );
  }
}

final _themes = <Object, ThemeData>{};

/// Building a theme is slow and these are needed by many widgets.
ThemeData _cached(
  String kind,
  TargetPlatform platform,
  ColorScheme Function() colors,
) => _themes.putIfAbsent((
  kind,
  platform,
  GnColors.bar.toARGB32(),
  stows.hyperlegibleFont.value,
), () => SaberTheme.createTheme(colors(), platform));
