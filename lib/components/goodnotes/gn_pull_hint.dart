import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/data/goodnotes/pull_new_page.dart';

/// Shown while the finger is held past the end of the note: the ring closes
/// when the new page is about to be added.
class GnPullHint extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => GnPill(
    child: Padding(
      padding: const .symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: .min,
        children: [
          SizedBox.square(
            dimension: 20,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: PullNewPage.hold,
              builder: (context, value, _) =>
                  CircularProgressIndicator(value: value, strokeWidth: 3),
            ),
          ),
          const SizedBox(width: 10),
          const Flexible(child: Text('Mantén para añadir una hoja')),
        ],
      ),
    ),
  );
}
