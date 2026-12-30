import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/app_name.dart';
import 'package:saber/components/files/file_tree.dart';
import 'package:saber/components/goodnotes/gn_chrome.dart';
import 'package:saber/data/routes.dart';

/// The sidebar of tablets and computers. Wide screens get the name of each
/// place next to its icon, and the tree of folders underneath.
class const LeftNavbar({
  super.key,
  final int selectedIndex = 0,
  final ValueChanged<int>? onDestinationSelected,
}) extends StatelessWidget {
  /// From this width the sidebar shows names and folders.
  static const extendedFrom = 900.0;

  @override
  Widget build(BuildContext context) =>
      GnDark(child: Builder(builder: _sidebar));

  Widget _sidebar(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final extended = MediaQuery.sizeOf(context).width >= extendedFrom;
    final routes = HomeRoutes.routes;

    return Semantics(
      container: true,
      child: Material(
        // Yaru draws its own window behind the sidebar
        color: theme.platform == .linux ? Colors.transparent : colors.surface,
        shape: BorderDirectional(end: BorderSide(color: colors.outlineVariant)),
        child: SafeArea(
          right: false,
          child: SizedBox(
            width: extended ? 240 : 72,
            child: Padding(
              padding: const .symmetric(horizontal: 10, vertical: 14),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 6,
                children: [
                  _Brand(extended: extended),
                  const SizedBox(height: 10),
                  for (int i = 0; i < routes.length; ++i)
                    _RouteTile(
                      route: routes[i],
                      selected: i == selectedIndex,
                      extended: extended,
                      onTap: () => onDestinationSelected?.call(i),
                    ),
                  if (extended) ...[
                    const Divider(height: 17),
                    const Expanded(child: FileTree()),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class const _Brand({required final bool extended}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final logo = SvgPicture.asset(
      'assets/icon/icon.svg',
      width: 32,
      height: 32,
      excludeFromSemantics: true,
    );
    if (!extended) return Center(child: logo);

    return Padding(
      padding: const .symmetric(horizontal: 8),
      child: Row(
        spacing: 10,
        children: [
          logo,
          Expanded(
            child: Text(
              appName,
              maxLines: 1,
              overflow: .ellipsis,
              style: TextTheme.of(context).titleMedium
                  ?.copyWith(fontWeight: .w700),
            ),
          ),
        ],
      ),
    );
  }
}

class const _RouteTile({
  required final HomeRoute route,
  required final bool selected,
  required final bool extended,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    const radius = BorderRadius.all(.circular(12));
    final icon = IconTheme.merge(
      data: IconThemeData(color: colors.onSurface, size: 24),
      child: route.destination.icon,
    );

    final tile = Semantics(
      selected: selected,
      child: Material(
        // the place you're in is only shaded
        color: selected ? colors.surfaceContainerHighest : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const .symmetric(horizontal: 12, vertical: 11),
            child: extended
                ? Row(
                    spacing: 14,
                    children: [
                      icon,
                      Expanded(
                        child: Text(
                          route.destination.label,
                          maxLines: 1,
                          overflow: .ellipsis,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 15,
                            fontWeight: selected ? .w700 : .w500,
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(child: icon),
          ),
        ),
      ),
    );
    if (extended) return tile;
    return Tooltip(message: route.destination.label, child: tile);
  }
}
