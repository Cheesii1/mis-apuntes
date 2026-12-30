import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/data/prefs.dart';

/// The home button and one tab per open document, on top of the editor and of
/// the home screens. Every tab has the same size whichever is open, so nothing
/// moves when going from one screen to another.
class GnTabBar extends StatelessWidget {
  const new({
    super.key,
    this.currentPath = '',
    this.currentTab,
    required this.onOpen,
    required this.onClose,
    this.onHome,
  });

  /// Empty on the home screens, and for documents without a tab of their own.
  final String currentPath;

  /// The editable name of the open document. Null on the home screens.
  final Widget? currentTab;

  final ValueChanged<String> onOpen, onClose;

  /// Goes back to the home screen; the tabs stay open. Null when already there.
  final VoidCallback? onHome;

  static const height = 44.0;

  static const _shape = BorderRadius.vertical(top: .circular(10));

  Widget _tab(ColorScheme colors, String path, {bool closable = true}) {
    final current = currentTab != null && path == currentPath;
    return Container(
      key: Key('gn-tab-$path'),
      constraints: const BoxConstraints(maxWidth: 240),
      height: 38,
      // the open document has the color of the toolbar, so they join
      decoration: BoxDecoration(
        color: current ? colors.surface : Colors.transparent,
        borderRadius: _shape,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: _shape,
          onTap: current ? null : () => onOpen(path),
          child: Row(
            children: [
              const SizedBox(width: 8),
              Expanded(
                child: current
                    ? currentTab!
                    : Text(
                        p.basename(path),
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
              ),
              if (closable)
                IconButton(
                  key: Key('gn-tab-close-$path'),
                  tooltip: 'Cerrar pestaña',
                  visualDensity: .compact,
                  iconSize: 16,
                  // too small to be a key of its own
                  style: const ButtonStyle(
                    backgroundColor: WidgetStatePropertyAll(Colors.transparent),
                    shape: WidgetStatePropertyAll(CircleBorder()),
                  ),
                  onPressed: () => onClose(path),
                  icon: const Icon(Symbols.close_rounded),
                ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return ValueListenableBuilder(
      valueListenable: stows.gnOpenTabs,
      builder: (context, paths, _) => Row(
        crossAxisAlignment: .end,
        spacing: 4,
        children: [
          IconButton(
            key: const Key('gn-home'),
            tooltip: 'Pantalla de inicio',
            onPressed: onHome ?? () {},
            // solid while that is the screen you're on
            style:
                gnKeyStyle(
                  colors,
                  GnInk.blue.of(colors),
                  solid: onHome == null,
                  radius: 10,
                ).copyWith(
                  padding: const WidgetStatePropertyAll(.only(bottom: 3)),
                  fixedSize: const WidgetStatePropertyAll(Size(44, 36)),
                  minimumSize: const WidgetStatePropertyAll(Size(44, 36)),
                  maximumSize: const WidgetStatePropertyAll(Size(44, 36)),
                  tapTargetSize: .shrinkWrap,
                  visualDensity: VisualDensity.standard,
                ),
            icon: const Icon(Symbols.home_rounded, size: 21, fill: 1),
          ),
          if (currentTab != null && !paths.contains(currentPath))
            Flexible(child: _tab(colors, currentPath, closable: false)),
          for (final path in paths) Flexible(child: _tab(colors, path)),
        ],
      ),
    );
  }
}
