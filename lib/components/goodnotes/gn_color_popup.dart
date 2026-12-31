import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:material_ui/material_ui.dart';

/// The colors offered by the [GnColorPopup].
const gnColorPresets = [
  Color(0xFF000000),
  Color(0xFF616161),
  Color(0xFF9E9E9E),
  Color(0xFFD0D0D0),
  Color(0xFFFFFFFF),
  Color(0xFFF44336),
  Color(0xFF9C27B0),
  Color(0xFFEF5350),
  Color(0xFFFF9E9E),
  Color(0xFFFF9800),
  Color(0xFF2196F3),
  Color(0xFF1E40FF),
  Color(0xFF4CAF50),
  Color(0xFF8BC34A),
  Color(0xFFFFEB3B),
];

/// Shows the palette and returns the chosen color, or null.
Future<Color?> showGnColorPopup(
  BuildContext context, {
  required String title,
  required Color current,
  List<Color> presets = gnColorPresets,
  VoidCallback? onRemove,
}) => showDialog<Color>(
  context: context,
  barrierColor: Colors.black12,
  builder: (context) => Dialog(
    alignment: .topCenter,
    insetPadding: const .fromLTRB(16, 120, 16, 16),
    child: SizedBox(
      width: 320,
      child: GnColorPopup(
        title: title,
        current: current,
        presets: presets,
        onRemove: onRemove,
      ),
    ),
  ),
);

/// Goodnotes-like palette with a wheel for any other color.
class GnColorPopup extends StatefulWidget {
  const new({
    super.key,
    required this.title,
    required this.current,
    this.presets = gnColorPresets,
    this.onRemove,
  });

  final String title;
  final Color current;
  final List<Color> presets;

  /// Takes the color being changed away, when it can be.
  final VoidCallback? onRemove;

  @override
  State<GnColorPopup> createState() => _GnColorPopupState();
}

class _GnColorPopupState extends State<GnColorPopup> {
  var wheel = false;
  late var picked = widget.current.withValues(alpha: 1);

  @override
  Widget build(BuildContext context) {
    final current = widget.current.withValues(alpha: 1).toARGB32();
    return SingleChildScrollView(
      padding: const .all(20),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        children: [
          Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          if (wheel) ...[
            ColorPicker(
              color: picked,
              pickersEnabled: const {
                ColorPickerType.wheel: true,
                ColorPickerType.primary: false,
                ColorPickerType.accent: false,
              },
              enableShadesSelection: false,
              wheelDiameter: 200,
              padding: .zero,
              onColorChanged: (color) => picked = color,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: .centerRight,
              child: FilledButton(
                key: const Key('gn-color-custom-ok'),
                onPressed: () => Navigator.of(context).pop(picked),
                child: const Text('Usar este color'),
              ),
            ),
          ] else
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (index, color) in widget.presets.indexed)
                  InkResponse(
                    key: Key('gn-preset-$index'),
                    onTap: () => Navigator.of(context).pop(color),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: .circle,
                        color: color,
                        border: Border.all(
                          color: color.toARGB32() == current
                              ? ColorScheme.of(context).primary
                              : ColorScheme.of(context).outlineVariant,
                          width: color.toARGB32() == current ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
                InkResponse(
                  key: const Key('gn-color-wheel'),
                  onTap: () => setState(() => wheel = true),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      shape: .circle,
                      gradient: SweepGradient(
                        colors: [
                          Colors.red,
                          Colors.yellow,
                          Colors.green,
                          Colors.cyan,
                          Colors.blue,
                          Colors.purple,
                          Colors.red,
                        ],
                      ),
                    ),
                    child: const Icon(Icons.add, color: Colors.white),
                  ),
                ),
              ],
            ),
          if (widget.onRemove case final remove?) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              key: const Key('gn-color-remove'),
              onPressed: () {
                Navigator.of(context).pop();
                remove();
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Quitar este color'),
            ),
          ],
        ],
      ),
    );
  }
}
