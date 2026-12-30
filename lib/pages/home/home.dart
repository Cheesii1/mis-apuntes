import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:saber/data/routes.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/goodnotes/open_tabs.dart';
import 'package:saber/components/goodnotes/gn_chrome.dart';
import 'package:saber/components/goodnotes/gn_tab_bar.dart';
import 'package:saber/components/navbar/responsive_navbar.dart';
import 'package:saber/components/goodnotes/gn_update_dialog.dart';
import 'package:saber/components/theming/dynamic_material_app.dart';
import 'package:saber/pages/home/browse.dart';
import 'package:saber/pages/home/recent_notes.dart';
import 'package:saber/pages/home/settings.dart';
import 'package:saber/pages/home/whiteboard.dart';

class HomePage extends StatefulWidget {
  const new({super.key, required this.subpage, required this.path});

  final String subpage;
  final String? path;

  @override
  State<HomePage> createState() => _HomePageState();

  static const recentSubpage = 'recent';
  static const browseSubpage = 'browse';
  static const whiteboardSubpage = 'whiteboard';
  static const settingsSubpage = 'settings';
  static const List<String> subpages = [
    recentSubpage,
    browseSubpage,
    whiteboardSubpage,
    settingsSubpage,
  ];
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    DynamicMaterialApp.addFullscreenListener(_setState);
    super.initState();
    _showDialogs();
  }

  void _showDialogs() async {
    await null; // initState must be completed before using context
    if (!mounted) return;
    GnUpdateDialog.showIfNewer(context);
  }

  void _setState() {
    if (mounted) setState(() {});
  }

  Widget get body {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: KeyedSubtree(
        key: ValueKey(widget.subpage),
        child: switch (widget.subpage) {
          HomePage.browseSubpage => BrowsePage(path: widget.path),
          HomePage.whiteboardSubpage => const Whiteboard(),
          HomePage.settingsSubpage => const SettingsPage(),
          _ => const RecentPage(),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // hide navbar in fullscreen whiteboard
    if (widget.subpage == HomePage.whiteboardSubpage &&
        DynamicMaterialApp.isFullscreen) {
      return body;
    }

    final navbar = ResponsiveNavbar(
      selectedIndex: HomePage.subpages.indexOf(widget.subpage),
      body: body,
    );

    // the whiteboard is an editor, which brings its own tab bar
    if (widget.subpage == HomePage.whiteboardSubpage) return navbar;

    // the documents left open keep their tabs on top, as in the editor
    return GnDark(
      child: ValueListenableBuilder(
        valueListenable: stows.gnOpenTabs,
        builder: (context, open, _) => Column(
          children: [
            if (open.isNotEmpty) _tabRow(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: open.isNotEmpty,
                child: navbar,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabRow() => GnBar(
    child: Builder(
      builder: (context) => AnnotatedRegion<SystemUiOverlayStyle>(
        // status bar icons that show over the bar
        value: ColorScheme.of(context).brightness == .light
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        child: Material(
          color: ColorScheme.of(context).surfaceContainerHigh,
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: GnTabBar.height,
              child: Align(
                alignment: .bottomLeft,
                child: GnTabBar(onOpen: _openTab, onClose: GnOpenTabs.close),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  void _openTab(String path) {
    if (GnOpenTabs.isGone(path)) {
      GnOpenTabs.close(path);
      return;
    }
    context.push(RoutePaths.editFilePath(path));
  }

  @override
  void dispose() {
    DynamicMaterialApp.removeFullscreenListener(_setState);

    super.dispose();
  }
}
