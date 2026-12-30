import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/goodnotes/pen_sizes.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:sbn/tool_id.dart';

class Pen extends Tool {
  @protected
  @visibleForTesting
  new({
    required this.name,
    required this.sizeMin,
    required this.sizeMax,
    required this.sizeStep,
    required this.icon,
    required this.options,
    required this.pressureEnabled,
    required this.color,
    required this.toolId,
  });

  new fountainPen()
    : name = t.editor.pens.fountainPen,
      sizeMin = 1,
      sizeMax = 25,
      sizeStep = 1,
      icon = fountainPenIcon,
      options = stows.lastFountainPenOptions.value,
      pressureEnabled = true,
      color = Color(stows.lastFountainPenColor.value),
      toolId = .fountainPen;

  new ballpointPen()
    : name = t.editor.pens.ballpointPen,
      sizeMin = 1,
      sizeMax = 25,
      sizeStep = 1,
      icon = ballpointPenIcon,
      options = stows.lastBallpointPenOptions.value,
      pressureEnabled = false,
      color = Color(stows.lastBallpointPenColor.value),
      toolId = .ballpointPen;

  final String name;
  final double sizeMin, sizeMax, sizeStep;
  late final int sizeStepsBetweenMinAndMax = ((sizeMax - sizeMin) / sizeStep)
      .round();
  final Object icon;

  @override
  final ToolId toolId;

  static const fountainPenIcon = FontAwesomeIcons.penFancy;
  static const ballpointPenIcon = FontAwesomeIcons.pen;

  static Stroke? currentStroke;
  Color color;
  bool pressureEnabled;
  StrokeOptions options;

  static var _currentPen = Pen.fountainPen();
  static Pen get currentPen => _currentPen;
  static set currentPen(Pen currentPen) {
    assert(
      currentPen is! Highlighter,
      'Use Highlighter.currentHighlighter instead',
    );
    assert(currentPen is! Pencil, 'Use Pencil.currentPencil instead');
    _currentPen = currentPen;
  }

  /// Keeps the color and thickness for the next time the app is opened.
  void saveSettings() {
    final argb = color.toARGB32();
    final (colorStow, optionsStow) = switch (toolId) {
      .fountainPen => (
        stows.lastFountainPenColor,
        stows.lastFountainPenOptions,
      ),
      .ballpointPen => (
        stows.lastBallpointPenColor,
        stows.lastBallpointPenOptions,
      ),
      .highlighter => (
        stows.lastHighlighterColor,
        stows.lastHighlighterOptions,
      ),
      .pencil => (stows.lastPencilColor, stows.lastPencilOptions),
      .shapePen => (stows.lastShapePenColor, stows.lastShapePenOptions),
      _ => throw StateError('$toolId is not a pen'),
    };
    colorStow.value = argb;
    // the options are changed in place, so the stow has to be told
    optionsStow.notifyListeners();
  }

  /// Where the stabilized line is, and where the pen really is.
  Offset? _smoothed, _raw;
  double? _rawPressure;

  void onDragStart(
    Offset position,
    EditorPage page,
    int pageIndex,
    double? pressure,
  ) {
    _smoothed = _raw = null;
    currentStroke = Stroke(
      color: color,
      pressureEnabled: pressureEnabled,
      options: options.copyWith(isComplete: false),
      pageIndex: pageIndex,
      page: page,
      toolId: toolId,
    )..lineStyle = GnPenSizes.lineStyle(this);
    onDragUpdate(position, pressure);
  }

  void onDragUpdate(Offset position, double? pressure) {
    _raw = position;
    _rawPressure = pressure;
    final amount = stows.gnStabilization.value / 100;
    final previous = _smoothed;
    final point = previous == null || amount <= 0
        ? position
        : Offset.lerp(previous, position, 1 - 0.9 * amount)!;
    _smoothed = point;
    currentStroke?.addPoint(point, pressure);
  }

  Stroke? onDragEnd() {
    // the stabilized line trails behind: finish where the pen was lifted
    if (_raw case final raw? when raw != _smoothed) {
      currentStroke?.addPoint(raw, _rawPressure);
    }
    _smoothed = _raw = null;
    final stroke = currentStroke;
    currentStroke = null;
    if (stroke == null) return null;

    return stroke
      ..options.isComplete = true
      ..markPolygonNeedsUpdating();
  }

  /// The default stroke options.
  ///
  /// Note that these are different to the default options in [StrokeOptions]
  /// e.g. [StrokeOptions.defaultSize] for historical reasons
  /// (i.e. [StrokeOptions.toJson] does not include default values.)
  static final defaultOptions = StrokeOptions(size: 5);

  static StrokeOptions get fountainPenOptions => defaultOptions.copyWith();
  static StrokeOptions get ballpointPenOptions => defaultOptions.copyWith();
  static StrokeOptions get shapePenOptions =>
      defaultOptions.copyWith(smoothing: 0, streamline: 0);
  static StrokeOptions get highlighterOptions =>
      defaultOptions.copyWith(size: 50);
  static StrokeOptions get pencilOptions => defaultOptions.copyWith(
    streamline: 0.1,
    start: StrokeEndOptions.start(taperEnabled: true, customTaper: 1),
    end: StrokeEndOptions.end(taperEnabled: true, customTaper: 1),
  );
}
