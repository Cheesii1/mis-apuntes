import 'package:material_ui/material_ui.dart';

/// Screens fade into each other without moving, so the tab bar that they
/// share stays still.
class const GnFadeTransitions() extends PageTransitionsBuilder {
  @override
  Duration get transitionDuration => const Duration(milliseconds: 180);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(
    opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
    child: child,
  );
}
