import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_preview.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';

enum GnPagesTab { pages, outline, bookmarks }

/// For the buttons that sit on the thumbnails: no key, so that the pages are
/// what is seen.
const _quiet = ButtonStyle(
  backgroundColor: WidgetStatePropertyAll(Colors.transparent),
  shape: WidgetStatePropertyAll(CircleBorder()),
  padding: WidgetStatePropertyAll(EdgeInsets.zero),
);

/// What the panel of pages asks the editor to do.
abstract class GnPagesActions {
  EditorCoreInfo get coreInfo;
  int get currentPageIndex;
  void scrollToPage(int pageIndex);

  /// The menu of [page], hung from [anchor].
  void showPageMenu(BuildContext anchor, EditorPage page);
  void showAddPageAtEnd(BuildContext anchor);
  void movePage(EditorPage page, int to);
  void toggleBookmark(EditorPage page);
  void editOutline(EditorPage page);
  void duplicatePages(Set<EditorPage> pages);
  void deletePages(Set<EditorPage> pages);
}

/// The pages of the document, hanging at the side as in Goodnotes: their
/// thumbnails, the outline and the bookmarks.
class GnPagesPanel extends StatefulWidget {
  const new({
    super.key,
    required this.actions,
    required this.pageMoved,
    required this.tab,
    required this.onTab,
  });

  final GnPagesActions actions;

  /// Fires when the document is scrolled.
  final Listenable pageMoved;

  final GnPagesTab tab;
  final ValueChanged<GnPagesTab> onTab;

  static const width = 296.0;

  @override
  State<GnPagesPanel> createState() => _GnPagesPanelState();
}

class _GnPagesPanelState extends State<GnPagesPanel> {
  GnPagesActions get actions => widget.actions;
  EditorCoreInfo get coreInfo => actions.coreInfo;

  /// The pages picked, or null while not picking.
  Set<EditorPage>? selected;

  static const _rowHeight = 200.0;

  late final scroll = ScrollController(
    // opens where the document is
    initialScrollOffset: (actions.currentPageIndex ~/ 2) * _rowHeight,
  );

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return Material(
      key: const Key('gn-pages-panel'),
      color: colors.surfaceContainerLow,
      elevation: 6,
      child: SizedBox(
        width: GnPagesPanel.width,
        child: Column(
          children: [
            _header(colors),
            const Divider(height: 1),
            Expanded(
              child: switch (widget.tab) {
                .pages => _grid(bookmarksOnly: false),
                .outline => _outline(),
                .bookmarks => _grid(bookmarksOnly: true),
              },
            ),
            if (selected case final selected?) _selectionBar(selected),
          ],
        ),
      ),
    );
  }

  Widget _header(ColorScheme colors) => Padding(
    padding: const .symmetric(horizontal: 8, vertical: 8),
    child: Row(
      children: [
        // keeps its room on the other tabs, so that they don't move
        Visibility(
          visible: !coreInfo.readOnly && widget.tab == .pages,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: IconButton(
            key: const Key('gn-panel-select'),
            tooltip: 'Seleccionar páginas',
            isSelected: selected != null,
            onPressed: () => setState(
              () => selected = selected == null ? <EditorPage>{} : null,
            ),
            icon: const Icon(Symbols.check_circle_rounded),
          ),
        ),
        const Spacer(),
        SegmentedButton<GnPagesTab>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: .pages,
              tooltip: 'Miniaturas',
              icon: Icon(
                Symbols.grid_view_rounded,
                key: Key('gn-panel-tab-pages'),
              ),
            ),
            ButtonSegment(
              value: .outline,
              tooltip: 'Esquema',
              icon: Icon(
                Symbols.format_list_bulleted_rounded,
                key: Key('gn-panel-tab-outline'),
              ),
            ),
            ButtonSegment(
              value: .bookmarks,
              tooltip: 'Marcadores',
              icon: Icon(
                Symbols.bookmark_rounded,
                key: Key('gn-panel-tab-bookmarks'),
              ),
            ),
          ],
          selected: {widget.tab},
          onSelectionChanged: (value) {
            selected = null;
            widget.onTab(value.single);
          },
        ),
        const Spacer(),
      ],
    ),
  );

  Widget _hint(String text) => Padding(
    padding: const .all(24),
    child: Text(
      text,
      textAlign: .center,
      style: TextStyle(color: ColorScheme.of(context).onSurfaceVariant),
    ),
  );

  Widget _grid({required bool bookmarksOnly}) {
    final pages = [
      for (final (index, page) in coreInfo.pages.indexed)
        if (!bookmarksOnly || page.bookmarked) (index, page),
    ];
    if (pages.isEmpty) {
      return _hint('Toca el marcador de una página para tenerla a mano aquí.');
    }
    final canAdd = !bookmarksOnly && !coreInfo.readOnly && selected == null;

    return ListenableBuilder(
      // the page in view gets the blue border
      listenable: widget.pageMoved,
      builder: (context, _) {
        final current = actions.currentPageIndex;
        return GridView.builder(
          controller: bookmarksOnly ? null : scroll,
          padding: const .all(10),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: _rowHeight,
            crossAxisSpacing: 8,
          ),
          itemCount: pages.length + (canAdd ? 1 : 0),
          itemBuilder: (context, i) {
            if (i == pages.length) return _addCard();
            final (index, page) = pages[i];
            return _cell(index, page, isCurrent: index == current);
          },
        );
      },
    );
  }

  Widget _cell(int index, EditorPage page, {required bool isCurrent}) {
    final colors = ColorScheme.of(context);
    final picking = selected;
    final picked = picking?.contains(page) ?? false;

    final thumbnail = GestureDetector(
      key: Key('gn-thumb-$index'),
      behavior: .opaque,
      onTap: () {
        if (picking == null) return actions.scrollToPage(index);
        setState(() => picked ? picking.remove(page) : picking.add(page));
      },
      child: Container(
        padding: const .all(2),
        decoration: BoxDecoration(
          borderRadius: const .all(.circular(6)),
          border: Border.all(
            color: picked || (picking == null && isCurrent)
                ? colors.primary
                : colors.outlineVariant,
            width: picked || (picking == null && isCurrent) ? 3 : 1,
          ),
        ),
        child: IgnorePointer(
          child: FittedBox(
            child: _Thumbnail(coreInfo: coreInfo, page: page),
          ),
        ),
      ),
    );

    final cell = Column(
      children: [
        Expanded(
          child: Stack(
            alignment: .center,
            children: [
              thumbnail,
              if (picking != null)
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: Icon(
                    picked
                        ? Symbols.check_circle_rounded
                        : Symbols.radio_button_unchecked_rounded,
                    fill: picked ? 1 : 0,
                    color: colors.primary,
                  ),
                )
              else if (!coreInfo.readOnly || page.bookmarked)
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    key: Key('gn-thumb-bookmark-$index'),
                    style: _quiet,
                    tooltip: page.bookmarked
                        ? 'Quitar de marcadores'
                        : 'Añadir a marcadores',
                    onPressed: coreInfo.readOnly
                        ? null
                        : () => actions.toggleBookmark(page),
                    icon: Icon(
                      Symbols.bookmark_rounded,
                      fill: page.bookmarked ? 1 : 0,
                      color: page.bookmarked
                          ? const Color(0xFFE5484D)
                          : Colors.black38,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: .center,
          children: [
            Text('${index + 1}', style: Theme.of(context).textTheme.labelLarge),
            Builder(
              builder: (context) => IconButton(
                key: Key('gn-thumb-menu-$index'),
                style: _quiet,
                tooltip: 'Opciones de la página ${index + 1}',
                visualDensity: VisualDensity.compact,
                onPressed: () => actions.showPageMenu(context, page),
                icon: const Icon(Symbols.more_horiz_rounded, size: 20),
              ),
            ),
          ],
        ),
      ],
    );

    if (coreInfo.readOnly || picking != null || widget.tab != .pages) {
      return cell;
    }
    // hold and drag to reorder
    return DragTarget<EditorPage>(
      onWillAcceptWithDetails: (details) => details.data != page,
      onAcceptWithDetails: (details) => actions.movePage(details.data, index),
      builder: (context, hovering, _) => LongPressDraggable<EditorPage>(
        data: page,
        feedback: Opacity(
          opacity: 0.8,
          child: Material(
            elevation: 6,
            child: SizedBox(
              width: 110,
              child: FittedBox(
                child: _Thumbnail(coreInfo: coreInfo, page: page),
              ),
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: cell),
        child: hovering.isEmpty
            ? cell
            : ColoredBox(color: colors.primaryContainer, child: cell),
      ),
    );
  }

  Widget _addCard() => Column(
    children: [
      Expanded(
        child: Builder(
          builder: (context) => InkWell(
            key: const Key('gn-panel-add'),
            borderRadius: const .all(.circular(6)),
            onTap: () => actions.showAddPageAtEnd(context),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: const .all(.circular(6)),
                border: Border.all(
                  color: ColorScheme.of(context).outlineVariant,
                ),
              ),
              child: const Column(
                mainAxisAlignment: .center,
                spacing: 4,
                children: [
                  Icon(Symbols.add_rounded, size: 28),
                  Text('Añadir página'),
                ],
              ),
            ),
          ),
        ),
      ),
      // lines up with the numbers of the other cells
      const SizedBox(height: 40),
    ],
  );

  Widget _outline() {
    final entries = [
      for (final (index, page) in coreInfo.pages.indexed)
        if (page.outlineTitle case final title?) (index, page, title),
    ];
    if (entries.isEmpty) {
      return _hint(
        'Para ordenar el documento en apartados, ve a una página y elige '
        '«Añadir al esquema» en el botón «Más».',
      );
    }
    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final (index, page, title) = entries[i];
        return ListTile(
          key: Key('gn-outline-$index'),
          title: Text(title, maxLines: 2, overflow: .ellipsis),
          subtitle: Text('Página ${index + 1}'),
          onTap: () => actions.scrollToPage(index),
          trailing: coreInfo.readOnly
              ? null
              : IconButton(
                  key: Key('gn-outline-edit-$index'),
                  tooltip: 'Cambiar o quitar',
                  onPressed: () => actions.editOutline(page),
                  icon: const Icon(Symbols.edit_rounded, size: 20),
                ),
        );
      },
    );
  }

  Widget _selectionBar(Set<EditorPage> picked) {
    void act(void Function(Set<EditorPage>) action) {
      final pages = {...picked};
      setState(() => selected = null);
      action(pages);
    }

    return Padding(
      padding: const .all(8),
      // one under the other if the names don't fit side by side
      child: OverflowBar(
        alignment: .spaceEvenly,
        overflowAlignment: .center,
        overflowSpacing: 4,
        children: [
          TextButton.icon(
            key: const Key('gn-panel-duplicate'),
            onPressed: picked.isEmpty
                ? null
                : () => act(actions.duplicatePages),
            icon: const Icon(Symbols.content_copy_rounded),
            label: const Text('Duplicar'),
          ),
          TextButton.icon(
            key: const Key('gn-panel-delete'),
            onPressed: picked.isEmpty ? null : () => act(actions.deletePages),
            style: TextButton.styleFrom(
              foregroundColor: ColorScheme.of(context).error,
            ),
            icon: const Icon(Symbols.delete_rounded),
            label: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }
}

/// One page drawn small. Typed text gets a copy of its own, so the page on
/// screen keeps its cursor and focus.
class _Thumbnail extends StatefulWidget {
  const new({required this.coreInfo, required this.page});

  final EditorCoreInfo coreInfo;
  final EditorPage page;

  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  late EditorPage copy = _copy();
  late var text = widget.page.quill.controller.document.toDelta();

  /// Strokes and pictures are shared with the page; only the text is copied.
  EditorPage _copy() =>
      widget.page.cloneForRasterization(rasterizeAllStrokes: true);

  @override
  void didUpdateWidget(_Thumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = widget.page.quill.controller.document.toDelta();
    if (oldWidget.page == widget.page &&
        now == text &&
        copy.backgroundImage == widget.page.backgroundImage) {
      return;
    }
    text = now;
    final old = copy;
    copy = _copy();
    _dispose(old);
  }

  /// After the frame, when nothing is using it any more.
  void _dispose(EditorPage page) => WidgetsBinding.instance
      .addPostFrameCallback((_) => page.disposeClonedData());

  @override
  void dispose() {
    _dispose(copy);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.coreInfo.pages.indexOf(widget.page);
    if (index < 0) return const SizedBox.shrink();
    final pages = [...widget.coreInfo.pages]..[index] = copy;
    return SizedBox(
      width: copy.size.width,
      height: copy.size.height,
      child: CanvasPreview(
        pageIndex: index,
        height: null,
        coreInfo: widget.coreInfo.copyWith(pages: pages),
      ),
    );
  }
}
