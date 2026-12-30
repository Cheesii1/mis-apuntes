import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/data/goodnotes/selection_ops.dart';
import 'package:saber/i18n/strings.g.dart';

/// What can be done with the lassoed content.
abstract class GnSelectionActions {
  /// The selected content on screen, or null if there is no selection.
  Rect? get boundsOnScreen;

  void pickColor();
  void cut();
  void copy();
  void duplicate();
  void pasteSelection();
  void delete();
  void saveAsImage();
  void createSticker();

  /// Dragging the handle: positions are on screen.
  void startResize(Offset position);
  void updateResize(Offset position);
  void endResize();
}

/// The menu and the resize handle that follow the selection.
class GnSelectionOverlay extends StatefulWidget {
  const new({super.key, required this.actions, required this.repaint});

  final GnSelectionActions actions;

  /// Tells when the page is scrolled or zoomed.
  final Listenable repaint;

  @override
  State<GnSelectionOverlay> createState() => _GnSelectionOverlayState();
}

class _GnSelectionOverlayState extends State<GnSelectionOverlay> {
  /// The selection, in the coordinates of this widget.
  Rect? _bounds;

  @override
  void initState() {
    super.initState();
    widget.repaint.addListener(_measureLater);
  }

  @override
  void dispose() {
    widget.repaint.removeListener(_measureLater);
    super.dispose();
  }

  /// The page is only in its new place once the frame has been laid out.
  void _measureLater() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

  void _measure() {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final global = widget.actions.boundsOnScreen;
    final local = global == null
        ? null
        : Rect.fromPoints(
            box.globalToLocal(global.topLeft),
            box.globalToLocal(global.bottomRight),
          );
    if (local != _bounds) setState(() => _bounds = local);
  }

  Widget _button(
    String key,
    String tooltip,
    IconData icon,
    VoidCallback onPressed, {
    required GnInk ink,
    required String label,
  }) => GnButton(
    key: Key('gn-select-$key'),
    tooltip: tooltip,
    ink: ink,
    label: label,
    width: 50,
    onPressed: onPressed,
    icon: Icon(icon),
  );

  @override
  Widget build(BuildContext context) {
    // the selection may have changed along with the editor
    _measureLater();
    final bounds = _bounds;
    if (bounds == null) return const SizedBox.expand();
    final actions = widget.actions;

    return LayoutBuilder(
      builder: (context, constraints) {
        const menuWidth = 344.0, menuHeight = 68.0;
        final below = bounds.bottom + 20;
        final top = below + menuHeight < constraints.maxHeight
            ? below
            : bounds.top - menuHeight - 12;
        return Stack(
          children: [
            Positioned(
              left: (bounds.center.dx - menuWidth / 2).clamp(
                8,
                (constraints.maxWidth - menuWidth - 8).clamp(
                  8,
                  double.infinity,
                ),
              ),
              top: top.clamp(8, constraints.maxHeight - menuHeight - 8),
              child: GnPill(
                child: Row(
                  mainAxisSize: .min,
                  spacing: 4,
                  children: [
                    _button(
                      'color',
                      t.editor.toolbar.toggleColors,
                      Symbols.palette_rounded,
                      actions.pickColor,
                      ink: .blue,
                      label: 'Color',
                    ),
                    _button(
                      'cut',
                      'Cortar',
                      Symbols.content_cut_rounded,
                      actions.cut,
                      ink: .orange,
                      label: 'Cortar',
                    ),
                    _button(
                      'duplicate',
                      t.editor.selectionBar.duplicate,
                      Symbols.control_point_duplicate_rounded,
                      actions.duplicate,
                      ink: .green,
                      label: 'Duplicar',
                    ),
                    _button(
                      'sticker',
                      'Crear pegatina',
                      Symbols.add_reaction_rounded,
                      actions.createSticker,
                      ink: .amber,
                      label: 'Pegatina',
                    ),
                    _button(
                      'delete',
                      t.editor.selectionBar.delete,
                      Symbols.delete_rounded,
                      actions.delete,
                      ink: .pink,
                      label: 'Borrar',
                    ),
                    PopupMenuButton<VoidCallback>(
                      key: const Key('gn-select-more'),
                      tooltip: 'Más opciones',
                      icon: const Icon(Symbols.more_horiz_rounded, size: 20),
                      onSelected: (action) => action(),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: actions.copy,
                          child: const Text('Copiar'),
                        ),
                        PopupMenuItem(
                          value: actions.pasteSelection,
                          enabled: !GnClipboard.isEmpty,
                          child: const Text('Pegar'),
                        ),
                        PopupMenuItem(
                          value: actions.saveAsImage,
                          child: const Text('Guardar como imagen'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // drag it to resize the selection
            Positioned(
              left: bounds.right - 6,
              top: bounds.bottom - 6,
              child: GestureDetector(
                key: const Key('gn-select-resize'),
                onPanStart: (details) =>
                    actions.startResize(details.globalPosition),
                onPanUpdate: (details) {
                  actions.updateResize(details.globalPosition);
                  _measureLater();
                },
                onPanEnd: (_) => actions.endResize(),
                onPanCancel: actions.endResize,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: ColorScheme.of(context).primary,
                    shape: .circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(
                    Symbols.open_in_full_rounded,
                    size: 14,
                    color: ColorScheme.of(context).onPrimary,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
