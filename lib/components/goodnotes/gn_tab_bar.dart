import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:saber/data/prefs.dart';

/// The home button and one tab per open document. The one of [currentPath]
/// shows [currentTab].
class GnTabBar extends StatelessWidget {
  const new({
    super.key,
    required this.currentPath,
    required this.currentTab,
    required this.onOpen,
    required this.onClose,
    required this.onHome,
  });

  /// Empty for documents that don't get a tab of their own (not loaded yet).
  final String currentPath;

  /// The back button and editable name of the current document.
  final Widget currentTab;

  final ValueChanged<String> onOpen, onClose;

  /// Goes back to the home screen; the tabs stay open.
  final VoidCallback onHome;

  static const _shape = BorderRadius.vertical(top: .circular(10));

  Widget _close(String path) => IconButton(
    key: Key('gn-tab-close-$path'),
    tooltip: 'Cerrar pestaña',
    visualDensity: .compact,
    iconSize: 16,
    onPressed: () => onClose(path),
    icon: const Icon(Symbols.close_rounded),
  );

  // the open document's tab has the color of the toolbar, so they join
  Widget _current(ColorScheme colors, bool closable) => Container(
    constraints: const BoxConstraints(maxWidth: 360),
    height: 38,
    padding: const .only(left: 4, right: 4),
    decoration: BoxDecoration(color: colors.surface, borderRadius: _shape),
    child: Row(
      children: [
        Expanded(child: currentTab),
        if (closable) _close(currentPath),
      ],
    ),
  );

  Widget _other(ColorScheme colors, String path) => Container(
    constraints: const BoxConstraints(maxWidth: 200),
    height: 36,
    child: Material(
      color: Colors.transparent,
      borderRadius: _shape,
      child: InkWell(
        key: Key('gn-tab-$path'),
        borderRadius: _shape,
        onTap: () => onOpen(path),
        child: Row(
          children: [
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                p.basename(path),
                maxLines: 1,
                overflow: .ellipsis,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
            _close(path),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return ValueListenableBuilder(
      valueListenable: stows.gnOpenTabs,
      builder: (context, paths, _) {
        final current = paths.contains(currentPath);
        return Row(
          crossAxisAlignment: .end,
          spacing: 4,
          children: [
            IconButton(
              key: const Key('gn-home'),
              tooltip: 'Pantalla de inicio',
              onPressed: onHome,
              icon: const Icon(Symbols.home_rounded),
            ),
            if (!current) Flexible(flex: 2, child: _current(colors, false)),
            for (final path in paths)
              if (path == currentPath)
                Flexible(flex: 2, child: _current(colors, true))
              else
                Flexible(child: _other(colors, path)),
          ],
        );
      },
    );
  }
}
