import 'package:material_ui/material_ui.dart';

/// Colors and small widgets of the Goodnotes-like editor layout.
abstract class GnColors {
  static const tabRow = Color(0xFF1F3561);
  static const toolRow = Color(0xFF2A4D80);
  static const surround = Color(0xFF1E1E1E);
  static const panel = Color(0xFF262626);
  static const accent = Color(0xFF0A84FF);
  static const selected = Color(0xFFD6DEEB);
}

/// The dark theme used by floating panels and dialogs of the editor.
ThemeData gnPanelTheme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: GnColors.accent,
    brightness: .dark,
  ),
);

/// A toolbar button: white on the blue bar, highlighted when [selected].
class GnButton extends StatelessWidget {
  const new({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
  });

  final Widget icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      isSelected: selected,
      icon: icon,
      style: IconButton.styleFrom(
        foregroundColor: selected ? GnColors.tabRow : Colors.white,
        disabledForegroundColor: Colors.white38,
        backgroundColor: selected ? GnColors.selected : Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: .all(.circular(10))),
        iconSize: 22,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

/// A rounded dark box floating over the page.
class GnPill extends StatelessWidget {
  const new({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: gnPanelTheme(),
      child: Material(
        color: GnColors.panel,
        elevation: 4,
        shape: const RoundedRectangleBorder(
          side: BorderSide(color: Colors.white12),
          borderRadius: .all(.circular(16)),
        ),
        child: Padding(
          padding: const .symmetric(horizontal: 8, vertical: 4),
          child: child,
        ),
      ),
    );
  }
}
