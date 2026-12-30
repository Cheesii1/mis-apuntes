import 'package:material_ui/material_ui.dart';

/// The name of a page of the home screen, at the top left.
class GnPageTitle extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  static const height = 72.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .only(left: 4),
    child: Text(
      text,
      style: TextTheme.of(context).headlineSmall?.copyWith(
        fontWeight: .w700,
        letterSpacing: -0.3,
        color: ColorScheme.of(context).onSurface,
      ),
    ),
  );
}
