import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_fade_transitions.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/data/constants.dart';
import 'package:saber/data/prefs.dart';
import 'package:sbn/font_fallbacks.dart';
import 'package:yaru/yaru.dart';

abstract class SaberTheme {
  /// Ballpoint blue: the accent of the app, unless the user picks one.
  static const defaultSeed = Color(0xFF2456E6);

  static ThemeData createTheme(
    ColorScheme colorScheme,
    TargetPlatform platform,
  ) {
    colorScheme = _adjustColorScheme(colorScheme, platform);
    final textTheme = _Components.textTheme(platform, colorScheme);

    // one look for every button: quiet, with color only for the main action
    final primary = colorScheme.primary;
    final outline = colorScheme.outlineVariant;
    final label = textTheme.labelLarge?.copyWith(fontWeight: .w600);
    const pill = WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder());
    final padding = const WidgetStatePropertyAll<EdgeInsetsGeometry>(
      .symmetric(horizontal: 18),
    );
    final mainButton = FilledButton.styleFrom(
      minimumSize: const Size(64, 42),
      padding: const .symmetric(horizontal: 18),
      shape: const StadiumBorder(),
      textStyle: label,
    );
    final plainButton = ButtonStyle(
      shape: pill,
      padding: padding,
      textStyle: WidgetStatePropertyAll(label),
    );
    final outlinedButton = plainButton.copyWith(
      side: WidgetStatePropertyAll(BorderSide(color: outline)),
      foregroundColor: WidgetStatePropertyAll(colorScheme.onSurface),
    );
    // for the controls that only know selected from not selected
    WidgetStateProperty<Color?> whenSelected(Color yes, Color no) =>
        WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? yes : no,
        );
    final chosen = colorScheme.primaryContainer;
    final onChosen = colorScheme.onPrimaryContainer;

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme,
      platform: platform,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: GnFadeTransitions(),
          TargetPlatform.windows: GnFadeTransitions(),
          TargetPlatform.linux: GnFadeTransitions(),
        },
      ),
      filledButtonTheme: FilledButtonThemeData(style: mainButton),
      elevatedButtonTheme: ElevatedButtonThemeData(style: outlinedButton),
      textButtonTheme: TextButtonThemeData(style: plainButton),
      outlinedButtonTheme: OutlinedButtonThemeData(style: outlinedButton),
      iconButtonTheme: IconButtonThemeData(style: gnIconStyle(colorScheme)),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: colorScheme.onPrimary,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: whenSelected(chosen, Colors.transparent),
          foregroundColor: whenSelected(onChosen, colorScheme.onSurface),
          iconColor: whenSelected(onChosen, colorScheme.onSurface),
          side: WidgetStatePropertyAll(BorderSide(color: outline)),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: .all(.circular(12))),
          ),
          textStyle: WidgetStatePropertyAll(label),
        ),
      ),
      chipTheme: ChipThemeData(
        color: whenSelected(chosen, Colors.transparent),
        checkmarkColor: onChosen,
        labelStyle: label?.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? onChosen
                : colorScheme.onSurface,
          ),
        ),
        side: BorderSide(color: outline),
        shape: const RoundedRectangleBorder(borderRadius: .all(.circular(10))),
      ),
      toggleButtonsTheme: ToggleButtonsThemeData(
        color: colorScheme.onSurface,
        fillColor: chosen,
        selectedColor: onChosen,
        borderColor: outline,
        selectedBorderColor: outline,
        borderRadius: const .all(.circular(12)),
      ),
      listTileTheme: ListTileThemeData(iconColor: colorScheme.onSurface),
      progressIndicatorTheme: _Components.progressIndicatorTheme,
      cardColor: colorScheme.surface,
      cardTheme: _Components.cardTheme(colorScheme),
      cupertinoOverrideTheme: _Components.cupertinoOverrideTheme,
      appBarTheme: platform.isCupertino
          ? _Components.appBarTheme
          : _Components.paperAppBarTheme(colorScheme),
      scaffoldBackgroundColor: platform.isCupertino
          ? null
          : colorScheme.surfaceContainer,
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: .all(.circular(20))),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const .all(.circular(12)),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(colorScheme.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: const .all(.circular(12)),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: colorScheme.outlineVariant),
      // the weight of the Material Symbols used all over the app
      iconTheme: IconThemeData(color: colorScheme.onSurface, weight: 300),
    );
  }

  static ThemeData createThemeFromSeed(
    Color seedColor,
    Brightness brightness,
    TargetPlatform platform, {
    @Deprecated(
      'High contrast is not implemented here. '
      'Use ColorScheme.withHighContrast() instead',
    )
    bool highContrast = false,
  }) {
    if (platform == .linux) {
      return getThemeFromYaru(seedColor, brightness, platform, highContrast);
    }

    final ColorScheme colorScheme;
    if (platform.isCupertino) {
      final bg = brightness == .light
          ? CupertinoColors.systemBackground.color
          : CupertinoColors.systemBackground.darkColor;
      colorScheme = ColorScheme.fromSeed(
        brightness: brightness,
        seedColor: seedColor,
        surface: bg,
        surfaceTint: bg,
        dynamicSchemeVariant: .neutral,
      );
    } else {
      colorScheme = paperColorScheme(seedColor, brightness);
    }
    return createTheme(colorScheme, platform);
  }

  /// White paper (or charcoal), neutral greys around it, and one accent:
  /// nothing on screen is tinted except what can be tapped or is selected.
  static ColorScheme paperColorScheme(Color seedColor, Brightness brightness) {
    final light = brightness == .light;
    final seeded = ColorScheme.fromSeed(
      brightness: brightness,
      seedColor: seedColor,
    );
    final primary = seedColor.toARGB32() == defaultSeed.toARGB32()
        ? (light ? defaultSeed : const Color(0xFF8AA6FF))
        : seeded.primary;
    final surface = light ? Colors.white : const Color(0xFF1F2023);
    final soft = Color.alphaBlend(
      primary.withValues(alpha: light ? 0.11 : 0.22),
      surface,
    );
    final onSurface = light ? const Color(0xFF1C2333) : const Color(0xFFF1F2F4);

    return seeded.copyWith(
      primary: primary,
      onPrimary: light ? Colors.white : const Color(0xFF0C1433),
      primaryContainer: soft,
      onPrimaryContainer: primary,
      secondaryContainer: soft,
      onSecondaryContainer: primary,
      surface: surface,
      surfaceTint: surface,
      onSurface: onSurface,
      onSurfaceVariant: light
          ? const Color(0xFF5D6677)
          : const Color(0xFFA6A9B0),
      surfaceContainerLowest: light ? Colors.white : const Color(0xFF101113),
      surfaceContainerLow: surface,
      // the background of the library, behind the pages
      surfaceContainer: light
          ? const Color(0xFFF5F6F8)
          : const Color(0xFF161719),
      surfaceContainerHigh: light
          ? const Color(0xFFEDEFF3)
          : const Color(0xFF2A2B2F),
      surfaceContainerHighest: light
          ? const Color(0xFFE4E7EC)
          : const Color(0xFF34363B),
      outline: light ? const Color(0xFF9AA2B1) : const Color(0xFF63666E),
      outlineVariant: light ? const Color(0xFFE2E5EB) : const Color(0xFF34363B),
    );
  }

  /// Adjusts certain colors in the [ColorScheme].
  static ColorScheme _adjustColorScheme(
    ColorScheme colorScheme,
    TargetPlatform platform,
  ) {
    if (!platform.isCupertino) return colorScheme;
    return colorScheme.copyWith(
      surface: colorScheme.brightness == .light
          ? CupertinoColors.white
          : CupertinoColors.darkBackgroundGray,
      // Hack: Mimic Material 3 Expressive color schemes by making
      // surfaceContainer much closer to surface.
      // Remove this when Flutter supports M3E natively.
      surfaceContainer: Color.lerp(
        colorScheme.surface,
        colorScheme.surfaceTint,
        0.02,
      )!,
    );
  }

  static ThemeData getThemeFromYaru(
    Color primaryColor,
    Brightness brightness,
    TargetPlatform platform,
    bool highContrast,
  ) {
    var base = brightness == .light
        ? createYaruLightTheme(
            primaryColor: primaryColor,
            fontFamily: stows.hyperlegibleFont.value
                ? 'AtkinsonHyperlegibleNext'
                : 'Adwaita Sans',
            fontFamilyFallback: saberSansSerifFontFallbacks,
          )
        : createYaruDarkTheme(
            primaryColor: primaryColor,
            fontFamily: stows.hyperlegibleFont.value
                ? 'AtkinsonHyperlegibleNext'
                : 'Adwaita Sans',
            fontFamilyFallback: saberSansSerifFontFallbacks,
          );
    base = base.copyWith(visualDensity: .defaultDensityForPlatform(platform));
    return getThemeFromYaruFixed(base, platform);
  }

  static ThemeData getThemeFromYaruFixed(
    ThemeData base,
    TargetPlatform platform,
  ) {
    final textTheme = _Components.textTheme(platform, base.colorScheme);
    final fontFamily = textTheme.bodyMedium!.fontFamily;
    final fontFamilyFallback = textTheme.bodyMedium!.fontFamilyFallback;
    final scaffoldBackgroundColor = base.colorScheme.isDark
        ? const Color(0xFF232323)
        : const Color(0xFFfafafa);
    return base.copyWith(
      platform: platform,
      textTheme: textTheme,
      progressIndicatorTheme: _Components.progressIndicatorTheme,
      cardTheme: _Components.cardTheme(base.colorScheme),
      cupertinoOverrideTheme: _Components.cupertinoOverrideTheme,
      listTileTheme: base.listTileTheme.copyWith(
        // Yaru forces list tiles to use Ubuntu font, fix that
        titleTextStyle: base.listTileTheme.titleTextStyle?.copyWith(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
        ),
        subtitleTextStyle: base.listTileTheme.subtitleTextStyle?.copyWith(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
        ),
        leadingAndTrailingTextStyle: base
            .listTileTheme
            .leadingAndTrailingTextStyle
            ?.copyWith(
              fontFamily: fontFamily,
              fontFamilyFallback: fontFamilyFallback,
            ),
      ),
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      appBarTheme: _Components.appBarTheme.copyWith(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scaffoldBackgroundColor,
      ),
    );
  }
}

abstract class _Components {
  static TextTheme textTheme(TargetPlatform platform, ColorScheme colorScheme) {
    final typography = Typography.material2021(
      platform: platform,
      colorScheme: colorScheme,
    );
    final textTheme = colorScheme.brightness == .dark
        ? typography.white
        : typography.black;

    if (stows.hyperlegibleFont.value) {
      return textTheme.withFont(
        fontFamily: 'AtkinsonHyperlegibleNext',
        fontFamilyFallback: saberSansSerifFontFallbacks,
      );
    } else if (platform == .linux) {
      // Flutter picks Roboto but Adwaita Sans is a better default
      return textTheme.withFont(fontFamily: 'Adwaita Sans');
    } else {
      return textTheme;
    }
  }

  static const progressIndicatorTheme = ProgressIndicatorThemeData(
    // ignore: deprecated_member_use
    year2023: false,
    stopIndicatorColor: Colors.transparent,
  );

  static CardThemeData cardTheme(ColorScheme colorScheme) {
    return CardThemeData(
      elevation: 0,
      color: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: const .all(.circular(kSaberCardRadius)),
        side: BorderSide(
          color: colorScheme.outlineVariant,
          width: colorScheme.isHighContrast
              ? kSaberBorderWidthAccessible
              : kSaberBorderWidthInaccessible,
        ),
      ),
    );
  }

  static const cupertinoOverrideTheme = NoDefaultCupertinoThemeData(
    applyThemeToAll: true,
  );

  static const appBarTheme = AppBarTheme(centerTitle: false);

  static AppBarTheme paperAppBarTheme(ColorScheme colorScheme) => AppBarTheme(
    centerTitle: false,
    backgroundColor: colorScheme.surfaceContainer,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
  );
}

extension SaberThemePlatform on TargetPlatform {
  bool get isCupertino => switch (this) {
    .iOS => true,
    .macOS => true,
    _ => false,
  };

  bool get isMaterialNative => switch (this) {
    .android => true,
    .fuchsia => true,
    _ => false,
  };
}
