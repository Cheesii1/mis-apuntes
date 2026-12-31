import 'dart:math';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_chrome.dart';
import 'package:saber/data/prefs.dart';
import 'package:stow/stow.dart';

/// Shows «Preferencias»: a window over the page, with its sections down the
/// side, that grows in and out.
Future<void> showGnPreferences(BuildContext context) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: Colors.black54,
  transitionDuration: const Duration(milliseconds: 240),
  pageBuilder: (context, _, _) =>
      const SafeArea(child: GnDark(child: GnPreferences())),
  transitionBuilder: (context, animation, _, child) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
        child: child,
      ),
    );
  },
);

enum _Section {
  gestures('Gestos', Symbols.gesture_rounded, Color(0xFFF5A623)),
  tools('Herramientas', Symbols.construction_rounded, Color(0xFF8BC34A));

  const _Section(this.title, this.icon, this.color);

  final String title;
  final IconData icon;

  /// Of the icon, to find the section at a glance.
  final Color color;
}

/// The switches of what the pen and the fingers do.
class GnPreferences extends StatefulWidget {
  const new({super.key});

  @override
  State<GnPreferences> createState() => _GnPreferencesState();
}

class _GnPreferencesState extends State<GnPreferences> {
  var _section = _Section.gestures;

  /// Whether the window is too narrow for a column down the side.
  var _narrow = false;

  void _set(Stow<dynamic, bool, dynamic> stow, bool value) =>
      setState(() => stow.value = value);

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        _narrow = constraints.maxWidth < 600;
        final sections = [for (final s in _Section.values) _tab(s)];
        final content = AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: ListView(
            key: ValueKey(_section),
            padding: const .fromLTRB(16, 14, 16, 6),
            children: switch (_section) {
              .gestures => _gestures(),
              .tools => _tools(),
            },
          ),
        );

        return Center(
          child: Padding(
            padding: .all(_narrow ? 10 : 24),
            child: ConstrainedBox(
              // most of a tablet's screen, floating over the page
              constraints: const BoxConstraints(maxWidth: 1180, maxHeight: 820),
              child: Material(
                color: colors.surface,
                elevation: 12,
                clipBehavior: .antiAlias,
                borderRadius: const .all(.circular(16)),
                child: _narrow
                    ? Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          _header(),
                          Padding(
                            padding: const .symmetric(horizontal: 8),
                            child: Row(
                              children: [
                                for (final tab in sections)
                                  Expanded(child: tab),
                              ],
                            ),
                          ),
                          Expanded(child: content),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: .stretch,
                        children: [
                          ColoredBox(
                            color: colors.surfaceContainerHigh,
                            child: SizedBox(
                              width: 196,
                              child: Column(
                                crossAxisAlignment: .stretch,
                                children: [
                                  _header(),
                                  for (final tab in sections)
                                    Padding(
                                      padding: const .symmetric(horizontal: 8),
                                      child: tab,
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(child: content),
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header() => Padding(
    padding: const .fromLTRB(4, 8, 8, 8),
    child: Row(
      children: [
        IconButton(
          key: const Key('gn-pref-close'),
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Symbols.close_rounded),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            'Preferencias',
            overflow: .ellipsis,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
      ],
    ),
  );

  Widget _tab(_Section section) {
    final colors = ColorScheme.of(context);
    final selected = section == _section;
    return Padding(
      padding: const .only(bottom: 4),
      child: Material(
        color: selected
            ? colors.primary.withValues(alpha: 0.18)
            : Colors.transparent,
        borderRadius: const .all(.circular(12)),
        clipBehavior: .antiAlias,
        child: InkWell(
          key: Key('gn-pref-tab-${section.name}'),
          onTap: () => setState(() => _section = section),
          child: Padding(
            padding: const .symmetric(horizontal: 12, vertical: 11),
            child: Row(
              mainAxisAlignment: _narrow ? .center : .start,
              children: [
                Icon(section.icon, size: 20, color: section.color),
                const SizedBox(width: 10),
                Flexible(child: Text(section.title, overflow: .ellipsis)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _gestures() => [
    _row(
      name: 'scribble',
      preview: const GnGesturePreview(.scribble),
      title: 'Tachar para borrar',
      explanation:
          'Haz un garabato de ida y vuelta sobre algo escrito y se borra. '
          'Con Deshacer vuelve.',
      stow: stows.gnScribbleErase,
    ),
    _row(
      name: 'shapes',
      preview: const GnGesturePreview(.shapes),
      title: 'Formas perfectas',
      explanation:
          'Dibuja una forma de un solo trazo y deja quieto el lápiz al final '
          'para que quede perfecta.',
      stow: stows.gnDrawAndHold,
    ),
    _row(
      name: 'straighten',
      preview: const GnGesturePreview(.straighten),
      title: 'Enderezar al levantar',
      explanation:
          'Las rectas, círculos y cuadrados quedan limpios al levantar el '
          'lápiz. Con Deshacer recuperas tu trazo.',
      stow: stows.autoStraightenLines,
    ),
    _row(
      name: 'finger-undo',
      preview: const GnGesturePreview(.undo),
      title: 'Deshacer y rehacer',
      explanation: 'Toca con dos dedos para deshacer o con tres para rehacer.',
      stow: stows.gnFingerUndo,
    ),
    _row(
      name: 'snap',
      preview: const GnGesturePreview(.highlight),
      title: 'Resaltador ajustado al texto',
      explanation:
          'En un PDF, el resaltador se coloca solo sobre las palabras por las '
          'que pasas. Con Deshacer recuperas tu trazo.',
      stow: stows.gnSnapHighlighter,
    ),
  ];

  List<Widget> _tools() {
    final colorsChanged =
        stows.gnInkColors.value.isNotEmpty ||
        stows.gnHighlighterColors.value.isNotEmpty;
    return [
      if (!stows.hideFingerDrawingToggle.value) ...[
        _heading('Herramientas'),
        _switchRow(
          name: 'pencil-only',
          preview: const Icon(Symbols.stylus_rounded),
          title: 'Solo lápiz',
          explanation:
              'Se dibuja con el lápiz. El dedo sirve para moverte y hacer '
              'zoom.',
          value: !stows.editorFingerDrawing.value,
          onChanged: (value) => _set(stows.editorFingerDrawing, !value),
        ),
      ],
      _heading('Página'),
      _row(
        name: 'zoom',
        preview: const Icon(Symbols.zoom_in_rounded),
        title: 'Control de zoom',
        explanation:
            'Muestra abajo el porcentaje de zoom, con un candado para fijarlo.',
        stow: stows.gnZoomControl,
      ),
      _row(
        name: 'guides',
        preview: const Icon(Symbols.align_horizontal_center_rounded),
        title: 'Guías de alineación',
        explanation:
            'Al mover algo con el lazo, se alinea con el centro y los bordes '
            'de la página y con lo demás.',
        stow: stows.gnAlignGuides,
      ),
      _row(
        name: 'tap-type',
        preview: const Icon(Symbols.keyboard_rounded),
        title: 'Tocar para escribir con teclado',
        explanation:
            'Con «Solo lápiz», toca la página con el dedo para escribir ahí '
            'con el teclado.',
        stow: stows.gnTapToType,
      ),
      _framed(
        preview: const Icon(Symbols.palette_rounded),
        card: Padding(
          padding: const .fromLTRB(14, 4, 8, 4),
          child: Row(
            children: [
              const Expanded(child: Text('Colores de fábrica')),
              TextButton(
                key: const Key('gn-pref-restore-colors'),
                onPressed: colorsChanged
                    ? () => setState(() {
                        stows.gnInkColors.value = [];
                        stows.gnHighlighterColors.value = [];
                      })
                    : null,
                child: const Text('Restaurar'),
              ),
            ],
          ),
        ),
        explanation:
            'Vuelve a los colores del principio en el bolígrafo y el '
            'resaltador.',
      ),
    ];
  }

  Widget _heading(String text) => Padding(
    padding: const .fromLTRB(4, 0, 4, 10),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _row({
    required String name,
    required Widget preview,
    required String title,
    required String explanation,
    required Stow<dynamic, bool, dynamic> stow,
  }) => _switchRow(
    name: name,
    preview: preview,
    title: title,
    explanation: explanation,
    value: stow.value,
    onChanged: (value) => _set(stow, value),
  );

  Widget _switchRow({
    required String name,
    required Widget preview,
    required String title,
    required String explanation,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => _framed(
    preview: preview,
    explanation: explanation,
    card: InkWell(
      key: Key('gn-pref-$name'),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const .fromLTRB(14, 4, 8, 4),
        child: Row(
          children: [
            Expanded(child: Text(title)),
            Switch(
              value: value,
              onChanged: onChanged,
              thumbIcon: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? const Icon(Symbols.check_rounded)
                    : null,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// The little drawing at the side, the card, and what it says below.
  Widget _framed({
    required Widget preview,
    required Widget card,
    required String explanation,
  }) {
    final colors = ColorScheme.of(context);
    return Padding(
      padding: const .only(bottom: 14),
      child: Row(
        crossAxisAlignment: .start,
        children: [
          Container(
            width: _narrow ? 60 : 108,
            height: _narrow ? 50 : 88,
            alignment: .center,
            decoration: BoxDecoration(
              color: colors.surfaceContainerHigh,
              borderRadius: const .all(.circular(12)),
            ),
            child: preview,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                Material(
                  color: colors.surfaceContainerHigh,
                  borderRadius: const .all(.circular(12)),
                  clipBehavior: .antiAlias,
                  child: card,
                ),
                Padding(
                  padding: const .fromLTRB(14, 6, 8, 0),
                  child: Text(
                    explanation,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What each drawing shows.
enum GnGesture { scribble, shapes, straighten, undo, highlight }

/// A small drawing that shows a gesture over and over.
class GnGesturePreview extends StatefulWidget {
  const new(this.gesture, {super.key});

  final GnGesture gesture;

  @override
  State<GnGesturePreview> createState() => _GnGesturePreviewState();
}

class _GnGesturePreviewState extends State<GnGesturePreview>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // with animations turned off, one telling moment stands still
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock
        ..stop()
        ..value = widget.gesture == .undo ? 0.22 : 0.55;
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: CustomPaint(
      painter: _GesturePainter(
        widget.gesture,
        _clock,
        ColorScheme.of(context).onSurface,
      ),
    ),
  );
}

/// Draws on a board of 76 × 62, whatever the size of the tile.
class _GesturePainter extends CustomPainter {
  new(this.gesture, this.clock, this.ink) : super(repaint: clock);

  final GnGesture gesture;
  final Animation<double> clock;
  final Color ink;

  static const _board = Size(76, 62);
  static const _marker = Color(0xFFFFD54F);

  /// How far through the part of the loop between [from] and [to] it is.
  static double _part(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0, 1).toDouble();

  Paint _pen(double opacity, {double width = 2, Color? color}) => Paint()
    ..style = .stroke
    ..strokeCap = .round
    ..strokeJoin = .round
    ..strokeWidth = width
    ..color = (color ?? ink).withValues(alpha: opacity);

  Path _through(List<Offset> points) => Path()
    ..moveTo(points.first.dx, points.first.dy)
    ..addPolygon(points, false);

  /// The first [fraction] of [points], with a dot where the pen is.
  void _drawing(
    Canvas canvas,
    List<Offset> points,
    double fraction,
    double opacity, {
    double width = 2,
    Color? color,
    bool tip = true,
  }) {
    if (fraction <= 0 || opacity <= 0) return;
    final count = max(2, (points.length * fraction).round());
    final drawn = points.sublist(0, min(count, points.length));
    canvas.drawPath(_through(drawn), _pen(opacity, width: width, color: color));
    if (tip && fraction < 1) {
      canvas.drawCircle(
        drawn.last,
        3,
        Paint()..color = ink.withValues(alpha: 0.55 * opacity),
      );
    }
  }

  /// [from] turning into [to], point by point.
  static List<Offset> _morph(List<Offset> from, List<Offset> to, double t) => [
    for (var i = 0; i < from.length; i++)
      Offset.lerp(from[i], to[i], Curves.easeInOut.transform(t))!,
  ];

  /// The word «Hola» as a pen would write it, centered on [center].
  static Path _hola(Offset center) {
    final at = center - const Offset(22, 9);
    final path = Path();
    void line(List<Offset> points) =>
        path.addPolygon([for (final point in points) at + point], false);
    void round(double x) =>
        path.addOval(Rect.fromCircle(center: at + Offset(x, 13), radius: 5));

    line(const [Offset(0, 0), Offset(0, 18)]);
    line(const [Offset(10, 0), Offset(10, 18)]);
    line(const [Offset(0, 9), Offset(10, 9)]);
    round(19);
    line(const [Offset(29, 0), Offset(29, 16), Offset(31, 18)]);
    round(39);
    line(const [Offset(44, 8), Offset(44, 18)]);
    return path;
  }

  /// Draws the first [fraction] of [path], stroke after stroke.
  static void _trace(Canvas canvas, Path path, double fraction, Paint paint) {
    final strokes = path.computeMetrics().toList();
    var left =
        strokes.fold<double>(0, (sum, stroke) => sum + stroke.length) *
        fraction;
    for (final stroke in strokes) {
      if (left <= 0) return;
      canvas.drawPath(stroke.extractPath(0, min(left, stroke.length)), paint);
      left -= stroke.length;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / _board.width, size.height / _board.height);
    canvas
      ..translate(
        (size.width - _board.width * scale) / 2,
        (size.height - _board.height * scale) / 2,
      )
      ..scale(scale);
    final t = clock.value;
    switch (gesture) {
      case .scribble:
        _scribble(canvas, t);
      case .shapes:
        _shapes(canvas, t);
      case .straighten:
        _straighten(canvas, t);
      case .undo:
        _undo(canvas, t);
      case .highlight:
        _highlight(canvas, t);
    }
  }

  /// A word is written, scratched out, and gone.
  void _scribble(Canvas canvas, double t) {
    final gone = 1 - _part(t, 0.68, 0.8);
    _trace(
      canvas,
      _hola(const Offset(38, 31)),
      _part(t, 0.02, 0.28),
      _pen(gone),
    );
    _drawing(
      canvas,
      [
        // from side to side of the word, up and down
        for (var i = 0; i <= 60; i++)
          Offset(15 + i * 0.77, 21 + 20 * ((i / 5) % 2 - 1).abs()),
      ],
      _part(t, 0.36, 0.64),
      gone,
    );
  }

  /// A wobbly circle, held still, turns into a perfect one.
  void _shapes(Canvas canvas, double t) {
    final gone = 1 - _part(t, 0.88, 0.98);
    Offset at(int i, double wobble) {
      final angle = -pi / 2 + 2 * pi * i / 72;
      final radius =
          20 + wobble * (1.7 * sin(3 * angle) + 0.9 * cos(5 * angle));
      return Offset(38 + radius * cos(angle), 31 + radius * sin(angle));
    }

    final rough = [for (var i = 0; i <= 72; i++) at(i, 1)];
    final round = [for (var i = 0; i <= 72; i++) at(i, 0)];
    final turned = _part(t, 0.62, 0.72);
    if (turned > 0) {
      canvas.drawPath(_through(_morph(rough, round, turned)), _pen(gone));
      return;
    }
    final drawn = _part(t, 0.04, 0.46);
    _drawing(canvas, rough, drawn, gone);
    // the pen resting where it ended
    final held = _part(t, 0.46, 0.62);
    if (held > 0) {
      canvas.drawCircle(
        rough.last,
        3 + 4 * held,
        Paint()..color = ink.withValues(alpha: 0.35),
      );
    }
  }

  /// A shaky line comes out straight when the pen lifts.
  void _straighten(Canvas canvas, double t) {
    final gone = 1 - _part(t, 0.88, 0.98);
    Offset at(int i, double wobble) {
      final x = 14 + i * 1.2;
      return Offset(x, 44 - (x - 14) * 0.5 + wobble * 3.5 * sin(x / 4.5));
    }

    final shaky = [for (var i = 0; i <= 40; i++) at(i, 1)];
    final straight = [for (var i = 0; i <= 40; i++) at(i, 0)];
    final turned = _part(t, 0.56, 0.68);
    if (turned > 0) {
      canvas.drawPath(_through(_morph(shaky, straight, turned)), _pen(gone));
    } else {
      _drawing(canvas, shaky, _part(t, 0.04, 0.48), gone);
    }
  }

  /// Two fingers take the second word away, three bring it back.
  void _undo(Canvas canvas, double t) {
    List<Offset> word(double left) => [
      for (var i = 0; i <= 6; i++) Offset(left + i * 3.6, i.isEven ? 29 : 19),
    ];

    void fingers(int count, double from, double to) {
      final shown = min(
        _part(t, from, from + 0.05),
        1 - _part(t, to, to + 0.08),
      );
      if (shown <= 0) return;
      for (var i = 0; i < count; i++) {
        canvas.drawCircle(
          Offset(38 + (i - (count - 1) / 2) * 11, 46),
          4.2,
          Paint()..color = ink.withValues(alpha: 0.6 * shown),
        );
      }
    }

    canvas.drawPath(_through(word(10)), _pen(1));
    if (t < 0.28 || t >= 0.68) {
      canvas.drawPath(_through(word(44)), _pen(1));
    }
    fingers(2, 0.18, 0.32);
    fingers(3, 0.58, 0.72);
  }

  /// A crooked stroke of highlighter settles on the word.
  void _highlight(Canvas canvas, double t) {
    final gone = 1 - _part(t, 0.88, 0.98);
    final crooked = [
      for (var i = 0; i <= 40; i++)
        Offset(13 + i * 1.2, 34 + 5 * sin(i / 7) - i * 0.12),
    ];
    final settled = [for (var i = 0; i <= 40; i++) Offset(13 + i * 1.27, 31)];
    final turned = _part(t, 0.56, 0.68);
    if (turned > 0) {
      canvas.drawPath(
        _through(_morph(crooked, settled, turned)),
        _pen(0.45 * gone, width: 13 + 9 * turned, color: _marker)
          ..strokeCap = .butt,
      );
    } else {
      _drawing(
        canvas,
        crooked,
        _part(t, 0.08, 0.46),
        0.45 * gone,
        width: 13,
        color: _marker,
      );
    }
    canvas.drawPath(_hola(const Offset(38, 31)), _pen(1));
  }

  @override
  bool shouldRepaint(_GesturePainter oldDelegate) =>
      gesture != oldDelegate.gesture || ink != oldDelegate.ink;
}
