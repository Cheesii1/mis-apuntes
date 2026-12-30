import 'package:flutter/gestures.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/image/editor_image.dart';

/// What the pages need to put text boxes on themselves.
abstract class GnTextBoxes {
  /// The box being typed into.
  TextBoxImage? get typing;

  /// The page was tapped where there is no box.
  void tapPage(int pageIndex, Offset position);
  void editBox(TextBoxImage box);
  void typed();
  void finishTyping();
  void deleteBox(TextBoxImage box);

  /// A box was dragged or resized from [before].
  void boxMoved(TextBoxImage box, Rect before);

  /// Scrolls up by [pixels], to keep the words above the keyboard.
  void revealBy(double pixels);
}

/// A page while the text tool is in hand: a tap on it makes a box there,
/// and a tap on a box types into it.
class GnTextLayer extends StatelessWidget {
  const new({
    super.key,
    required this.pageIndex,
    required this.pageSize,
    required this.images,
    required this.boxes,
  });

  final int pageIndex;
  final Size pageSize;
  final List<EditorImage> images;
  final GnTextBoxes boxes;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: .none,
    children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: .opaque,
          onTapUp: (details) => boxes.tapPage(pageIndex, details.localPosition),
        ),
      ),
      for (final box in images.whereType<TextBoxImage>())
        _GnTextBox(
          key: ObjectKey(box),
          box: box,
          boxes: boxes,
          pageSize: pageSize,
        ),
    ],
  );
}

class _GnTextBox extends StatefulWidget {
  const new({
    super.key,
    required this.box,
    required this.boxes,
    required this.pageSize,
  });

  final TextBoxImage box;
  final GnTextBoxes boxes;
  final Size pageSize;

  @override
  State<_GnTextBox> createState() => _GnTextBoxState();
}

class _GnTextBoxState extends State<_GnTextBox> with WidgetsBindingObserver {
  /// The buttons are in page units, big enough on a small screen too.
  static const _button = 72.0;

  late final text = TextEditingController(text: widget.box.text);
  final focus = FocusNode(debugLabel: 'Text box');
  final fieldKey = GlobalKey();
  Rect? before;

  TextBoxImage get box => widget.box;
  bool get typing => widget.boxes.typing == box;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  /// The keyboard came up or went away.
  @override
  void didChangeMetrics() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());

  void _reveal() {
    if (!mounted || !typing) return;
    final render = fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (render == null || !render.attached) return;
    final view = View.of(context);
    final visible =
        (view.physicalSize.height - view.viewInsets.bottom) /
        view.devicePixelRatio;
    final bottom = render.localToGlobal(render.size.bottomLeft(Offset.zero)).dy;
    // with room for the buttons under the words
    final hidden = bottom + 64 - visible;
    if (hidden > 0 && view.viewInsets.bottom > 0) {
      widget.boxes.revealBy(hidden);
    }
  }

  void _startMove([Object? _]) => before = box.dstRect;

  void _move(DragUpdateDetails details) {
    box.dstRect = box.dstRect.shift(details.delta);
  }

  void _resize(DragUpdateDetails details) {
    final rect = box.dstRect;
    box.dstRect = Rect.fromLTWH(
      rect.left,
      rect.top,
      rect.width + details.delta.dx,
      rect.height,
    );
  }

  void _endMove([Object? _]) {
    final start = before;
    before = null;
    if (start != null && start != box.dstRect) {
      widget.boxes.boxMoved(box, start);
    }
  }

  Widget _round(
    String key,
    String tooltip,
    IconData icon,
    Color color, {
    VoidCallback? onTap,
  }) => Tooltip(
    message: tooltip,
    child: GestureDetector(
      key: Key(key),
      onTap: onTap,
      child: Container(
        width: _button,
        height: _button,
        margin: const .only(top: 12, right: 12),
        decoration: BoxDecoration(
          color: color,
          shape: .circle,
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
        ),
        child: Icon(icon, size: _button * 0.55, color: Colors.white),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: box,
    builder: (context, _) {
      final primary = ColorScheme.of(context).primary;
      final rect = box.dstRect;
      if (!typing) {
        return Positioned.fromRect(
          rect: rect,
          child: GestureDetector(
            behavior: .opaque,
            // the box follows the finger from where it was taken
            dragStartBehavior: .down,
            onTap: () {
              text.text = box.text;
              widget.boxes.editBox(box);
            },
            onPanStart: _startMove,
            onPanUpdate: _move,
            onPanEnd: _endMove,
            child: DecoratedBox(
              position: .foreground,
              decoration: BoxDecoration(
                border: Border.all(
                  color: primary.withValues(alpha: 0.35),
                  width: 2,
                ),
              ),
              child: box.buildImageWidget(
                context: context,
                overrideBoxFit: null,
                isBackground: false,
                invert: false,
              ),
            ),
          ),
        );
      }

      // the buttons stay on the page, where they can be tapped
      const row = 4 * (_button + 12), height = _button + 12;
      final page = widget.pageSize;
      final width = rect.width < row ? row : rect.width;
      final left = (page.width - width).clamp(0.0, rect.left);
      final above = rect.bottom + height > page.height && rect.top >= height;

      return Positioned(
        left: left,
        top: above ? rect.top - height : rect.top,
        width: width,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          verticalDirection: above ? .up : .down,
          children: [
            Container(
              key: fieldKey,
              width: rect.width,
              margin: .only(left: rect.left - left),
              padding: const .all(TextBoxImage.padding),
              foregroundDecoration: BoxDecoration(
                border: Border.all(color: primary, width: 3),
              ),
              child: MediaQuery.withNoTextScaling(
                child: TextField(
                  key: const Key('gn-text-field'),
                  controller: text,
                  focusNode: focus,
                  autofocus: true,
                  maxLines: null,
                  style: box.style,
                  cursorColor: primary,
                  decoration: const .collapsed(hintText: null),
                  onChanged: (value) {
                    box.text = value;
                    widget.boxes.typed();
                    didChangeMetrics();
                  },
                  // the buttons beside the words aren't "outside"
                  onTapOutside: (_) {},
                ),
              ),
            ),
            Row(
              children: [
                _round(
                  'gn-text-done',
                  'Listo',
                  Symbols.check_rounded,
                  primary,
                  onTap: widget.boxes.finishTyping,
                ),
                GestureDetector(
                  dragStartBehavior: .down,
                  onPanStart: _startMove,
                  onPanUpdate: _move,
                  onPanEnd: _endMove,
                  child: _round(
                    'gn-text-move',
                    'Arrastra para mover',
                    Symbols.open_with_rounded,
                    Colors.blueGrey,
                  ),
                ),
                GestureDetector(
                  dragStartBehavior: .down,
                  onHorizontalDragStart: _startMove,
                  onHorizontalDragUpdate: _resize,
                  onHorizontalDragEnd: _endMove,
                  child: _round(
                    'gn-text-width',
                    'Arrastra para cambiar el ancho',
                    Symbols.arrows_outward_rounded,
                    Colors.blueGrey,
                  ),
                ),
                _round(
                  'gn-text-delete',
                  'Borrar la caja',
                  Symbols.delete_rounded,
                  ColorScheme.of(context).error,
                  onTap: () => widget.boxes.deleteBox(box),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
