import 'package:saber/data/goodnotes/line_style.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/pen.dart';

/// The three thickness buttons of each pen. Each one keeps the size the user
/// last gave it.
abstract class GnPenSizes {
  static const _ofPens = [2.0, 5.0, 10.0];
  static const _ofHighlighters = [30.0, 50.0, 80.0];

  static List<double> of(Pen pen) {
    final defaults = pen is Highlighter ? _ofHighlighters : _ofPens;
    return [
      for (final (index, size) in defaults.indexed)
        double.tryParse(_read('${pen.toolId.name}/$index') ?? '') ?? size,
    ];
  }

  /// Which of the three buttons is in use.
  static int selected(Pen pen) {
    final saved = int.tryParse(_read('${pen.toolId.name}/selected') ?? '');
    final sizes = of(pen);
    if (saved != null && saved >= 0 && saved < sizes.length) return saved;

    // the closest one, until the user picks
    double away(int index) => (sizes[index] - pen.options.size).abs();
    var closest = 0;
    for (var i = 1; i < sizes.length; i++) {
      if (away(i) < away(closest)) closest = i;
    }
    return closest;
  }

  static void select(Pen pen, int index) {
    pen.options.size = of(pen)[index];
    _write('${pen.toolId.name}/selected', '$index');
    pen.saveSettings();
  }

  /// Gives the button in use a new size.
  static void resize(Pen pen, double size) {
    final index = selected(pen);
    pen.options.size = size;
    _write('${pen.toolId.name}/selected', '$index');
    _write('${pen.toolId.name}/$index', '$size');
    pen.saveSettings();
  }

  /// The kind of line of this pen. The highlighter is always whole.
  static GnLineStyle lineStyle(Pen pen) =>
      pen is Highlighter ? .solid : .parse(_read('${pen.toolId.name}/line'));

  static void setLineStyle(Pen pen, GnLineStyle style) =>
      _write('${pen.toolId.name}/line', style.name);

  static String? _read(String key) {
    for (final entry in stows.gnPenSizes.value) {
      if (entry.startsWith('$key=')) return entry.substring(key.length + 1);
    }
    return null;
  }

  static void _write(String key, String value) {
    stows.gnPenSizes.value = [
      for (final entry in stows.gnPenSizes.value)
        if (!entry.startsWith('$key=')) entry,
      '$key=$value',
    ];
  }
}
