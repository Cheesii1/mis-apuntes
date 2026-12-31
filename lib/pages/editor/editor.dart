import 'package:saber/components/goodnotes/gn_chrome.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as flutter_quill;
import 'package:go_router/go_router.dart';
import 'package:keybinder/keybinder.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:saber/data/goodnotes/align_guides.dart';
import 'package:saber/data/goodnotes/page_bounds.dart';
import 'package:saber/data/goodnotes/smart_highlight.dart';
import 'package:saber/data/goodnotes/open_document.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/canvas.dart';
import 'package:saber/components/canvas/canvas_gesture_detector.dart';
import 'package:saber/components/canvas/canvas_image.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/save_indicator.dart';
import 'package:saber/components/editor/read_only_banner.dart';
import 'package:saber/components/goodnotes/gn_preferences.dart';
import 'package:saber/components/goodnotes/gn_add_page_panel.dart';
import 'package:saber/components/goodnotes/gn_background_sheet.dart';
import 'package:saber/components/goodnotes/gn_color_popup.dart';
import 'package:saber/components/goodnotes/gn_dropdown.dart';
import 'package:saber/components/goodnotes/gn_page_dialogs.dart';
import 'package:saber/components/goodnotes/gn_page_menus.dart';
import 'package:saber/components/goodnotes/gn_pages_panel.dart';
import 'package:saber/components/goodnotes/gn_selection_menu.dart';
import 'package:saber/components/goodnotes/gn_sticker_panel.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/goodnotes/gn_tab_bar.dart';
import 'package:saber/components/goodnotes/gn_tool_layer.dart';
import 'package:saber/components/goodnotes/gn_text_layer.dart';
import 'package:saber/components/goodnotes/gn_top_bar.dart';
import 'package:saber/components/theming/adaptive_alert_dialog.dart';
import 'package:saber/components/theming/adaptive_circular_progress_indicator.dart';
import 'package:saber/components/theming/dynamic_material_app.dart';
import 'package:saber/components/theming/saber_theme.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/editor_exporter.dart';
import 'package:saber/data/editor/editor_history.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/extensions/change_notifier_extensions.dart';
import 'package:saber/data/extensions/matrix4_extensions.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/goodnotes/draw_and_hold.dart';
import 'package:saber/data/goodnotes/open_tabs.dart';
import 'package:saber/data/goodnotes/scribble.dart';
import 'package:saber/data/goodnotes/selection_ops.dart';
import 'package:saber/data/goodnotes/shape_tool.dart';
import 'package:saber/data/goodnotes/sticker_store.dart';
import 'package:saber/data/nextcloud/saber_syncer.dart';
import 'package:saber/data/goodnotes/trash.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/routes.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/laser_pointer.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/data/tools/shape_pen.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/home/whiteboard.dart';
import 'package:sbn/change.dart';
import 'package:super_clipboard/super_clipboard.dart';

class const _PhotoInfo(final Uint8List bytes, final String extension);

class Editor extends StatefulWidget {
  new({super.key, String? path, this.customTitle, this.pdfPath, this.imagePath})
    : initialPath = path != null
          ? Future.value(path)
          : FileManager.newFilePath('/'),
      knownPath = path,
      needsNaming = path == null;

  /// The path of the document, if it was known from the start.
  final String? knownPath;

  final Future<String> initialPath;
  final bool needsNaming;

  final String? customTitle;
  final String? pdfPath;

  /// A picture to start a new note with.
  final String? imagePath;

  /// The file extension used by the app.
  /// Files with this extension are
  /// encoded in BSON format.
  static const extension = '.sbn2';

  /// The old file extension used by the app.
  /// Files with this extension are
  /// encoded in JSON format.
  static const extensionOldJson = '.sbn';

  static const double gapBetweenPages = 16;

  /// Returns true if [path] belongs to a hidden file
  /// used by other functions of the app
  static bool isReservedPath(String path) {
    return _reservedFilePaths.any((regex) => regex.hasMatch(path));
  }

  static final _reservedFilePaths = <RegExp>[
    RegExp(RegExp.escape(Whiteboard.filePath)),
  ];

  /// Whether the platform can rasterize a pdf
  static var canRasterPdf = true;

  @override
  State<Editor> createState() => EditorState();
}

class EditorState extends State<Editor>
    implements GnSelectionActions, GnPagesActions, GnTextBoxes {
  final log = Logger('EditorState');

  late var coreInfo = EditorCoreInfo.placeholder;

  final _canvasGestureDetectorKey = GlobalKey<CanvasGestureDetectorState>();
  final _transformationController = TransformationController();
  double get scrollY {
    final transformation = _transformationController.value;
    final scale = transformation.approxScale;
    final translation = transformation.getTranslation();
    final gestureDetector = _canvasGestureDetectorKey.currentState;

    if (gestureDetector == null) {
      log.warning('scrollY: Could not find CanvasGestureDetectorState');
      return translation.y / scale;
    } else {
      final middle = gestureDetector.containerBounds.maxHeight / 2;
      return (translation.y - middle) / scale + middle;
    }
  }

  var history = EditorHistory();

  late bool needsNaming = widget.needsNaming && stows.editorPromptRename.value;

  late Tool _currentTool = () {
    switch (stows.lastTool.value) {
      case .fountainPen:
        if (Pen.currentPen.toolId != stows.lastTool.value) {
          Pen.currentPen = Pen.fountainPen();
        }
        return Pen.currentPen;
      case .ballpointPen:
        if (Pen.currentPen.toolId != stows.lastTool.value) {
          Pen.currentPen = Pen.ballpointPen();
        }
        return Pen.currentPen;
      case .shapePen:
        if (Pen.currentPen.toolId != stows.lastTool.value) {
          Pen.currentPen = ShapePen();
        }
        return Pen.currentPen;
      case .highlighter:
        return Highlighter.currentHighlighter;
      case .pencil:
        return Pencil.currentPencil;
      case .eraser:
        return Eraser();
      case .select:
        return Select.currentSelect;
      case .textEditing:
        return Tool.textEditing;
      case .laserPointer:
        return LaserPointer.currentLaserPointer;
    }
  }();
  Tool get currentTool => _currentTool;
  set currentTool(Tool tool) {
    if (tool != Tool.textEditing) _finishTyping();
    _currentTool = tool;
    if (tool is! Eraser) _lastNonEraserTool = tool;
    stows.lastTool.value = tool.toolId;
  }

  /// Which floating panels of the editor are open.
  final gnPanels = GnPanels();

  final _hold = GnDrawAndHold();

  void _straightenHeldStroke() {
    final stroke = Pen.currentStroke, index = dragPageIndex;
    if (!mounted || stroke == null || index == null) return;
    if (!_hold.snap(stroke, pen: previousPosition)) return;
    HapticFeedback.selectionClick();
    coreInfo.pages[index].redrawStrokes();
  }

  ValueNotifier<SavingState> savingState = ValueNotifier(SavingState.saved);
  Timer? _delayedSaveTimer;
  Timer? _watchServerTimer;

  // used to prevent accidentally drawing when pinch zooming
  var lastSeenPointerCount = 0;
  Timer? _lastSeenPointerCountTimer;

  ValueNotifier<QuillStruct?> quillFocus = ValueNotifier(null);

  /// The last non-Eraser [currentTool] value.
  late Tool _lastNonEraserTool = Pen.currentPen;

  /// If the stylus button is pressed, or was pressed, during the current draw gesture.
  ///
  /// For now, this also includes when an [PointerDeviceKind.inverseStylus] is
  /// used since the stylus rear-end and stylus button currently act the same.
  /// If we add customized button bindings, we may have to separate this again.
  var stylusButtonWasPressed = false;

  /// The letters under the highlighter being drawn, on a page of a PDF.
  Future<List<GnLetter>>? _lettersUnderStroke;

  Future<List<GnLetter>> _readLetters(EditorPage page) async {
    try {
      return await gnPageLetters(page);
    } catch (e, st) {
      log.warning('No se pudo leer el texto del PDF', e, st);
      return const [];
    }
  }

  /// Puts the highlighter [strokes] that run over words straight onto them,
  /// as a change of its own: undoing it gives the drawn strokes back.
  /// A stroke not over words is tidied to [otherwise], if given.
  Future<void> _snapToText(
    EditorPage page,
    List<Stroke> strokes,
    Future<List<GnLetter>> read, {
    Stroke? otherwise,
  }) async {
    final letters = await read;
    if (!mounted || !strokes.every(page.strokes.contains)) return;

    final drawn = <Stroke>[];
    final marks = <Stroke>[];
    for (final stroke in strokes) {
      final found = gnSmartHighlight(stroke.centerLine, letters);
      if (found.isEmpty) continue;
      drawn.add(stroke);
      marks.addAll([
        for (final mark in found) gnMarkStroke(mark, like: stroke),
      ]);
    }

    if (drawn.isNotEmpty) {
      setState(() {
        drawn.forEach(page.strokes.remove);
        marks.forEach(page.insertStroke);
        history.recordChange(HistoricReplace(removed: drawn, added: marks));
      });
    } else if (otherwise != null) {
      setState(() => _swapStroke(page, strokes.single, otherwise));
      _offerOwnStroke(otherwise, strokes.single);
    } else {
      return;
    }
    page.redrawStrokes();
    autosaveAfterDelay();
  }

  /// How far the selection being moved was nudged to line it up.
  var _nudge = Offset.zero;

  /// [offset], the next step of the selection, changed so that it lines up
  /// with the page and what is on it.
  Offset _lineUp(Select select, EditorPage page, Offset offset) {
    final result = select.selectResult;
    final moved = [
      for (final stroke in result.strokes) stroke.inkBounds,
      for (final image in result.images) image.dstRect,
    ];
    if (moved.isEmpty) return offset;

    final found = gnAlign(
      // where it would be without the nudge it has now
      moved.reduce((a, b) => a.expandToInclude(b)).shift(offset - _nudge),
      [
        for (final image in page.images)
          if (!result.images.contains(image)) image.dstRect,
        // figures, not handwriting: every letter would pull at it
        for (final stroke in page.strokes)
          if (!result.strokes.contains(stroke) &&
              (stroke is CircleStroke ||
                  stroke is RectangleStroke ||
                  stroke.toolId == .shapePen))
            stroke.inkBounds,
      ],
      page.size,
    );
    final next = offset + found.nudge - _nudge;
    _nudge = found.nudge;
    page.alignGuides = (vertical: found.vertical, horizontal: found.horizontal);
    return next;
  }

  /// Pieces of the stroke being drawn, cut where the pen left the page.
  final _pieces = <Stroke>[];

  /// Where the pen is while it is off the page.
  Offset? _offPage;

  /// Draws on, keeping the ink on the page: it stops at the edge and goes on
  /// from there when the pen comes back.
  void _drawOnPage(Pen pen, EditorPage page, Offset position) {
    // a figure is pulled to size, so it stops growing at the edge
    if (pen is ShapePen || pen is GnShapeTool) {
      pen.onDragUpdate(gnClampToPage(position, page.size), currentPressure);
      return;
    }
    final inside = gnOnPage(position, page.size);
    if (_offPage case final from?) {
      if (!inside) {
        _offPage = position;
        return;
      }
      _offPage = null;
      pen.onDragStart(
        gnPageEdge(position, from, page.size),
        page,
        dragPageIndex!,
        currentPressure,
      );
      pen.onDragUpdate(position, currentPressure);
    } else if (inside) {
      pen.onDragUpdate(position, currentPressure);
    } else {
      pen.onDragUpdate(
        gnPageEdge(previousPosition, position, page.size),
        currentPressure,
      );
      _hold.cancel();
      final piece = pen.onDragEnd();
      if (piece != null && !piece.isEmpty) {
        page.insertStroke(piece);
        _pieces.add(piece);
      }
      _offPage = position;
    }
  }

  /// Shows the eraser ring at [position] of [page], or nowhere.
  void _showEraser(EditorPage page, Offset? position) {
    final tool = currentTool;
    page.eraserCursor = position == null || tool is! Eraser
        ? null
        : (at: position, radius: tool.size);
    page.redrawStrokes();
  }

  /// The pen or the mouse is over the canvas without touching it.
  void onHoverAt(Offset? global) {
    final index = global == null || currentTool is! Eraser
        ? null
        : onWhichPageIsFocalPoint(global);
    for (final (i, page) in coreInfo.pages.indexed) {
      if (i == index) {
        _showEraser(page, page.renderBox!.globalToLocal(global!));
      } else if (page.eraserCursor != null) {
        _showEraser(page, null);
      }
    }
  }

  @override
  void initState() {
    DynamicMaterialApp.addFullscreenListener(_setState);
    // the selection is shared: don't bring one along from another document
    Select.currentSelect.unselect();

    // the whiteboard is part of the home screen, not a document of its own
    if (widget.customTitle == null) onScreen = this;

    _initAsync();
    _assignKeybindings();

    super.initState();
  }

  /// The editor the user is in, if any.
  static EditorState? onScreen;

  final _loading = Completer<void>();

  /// Shows another document instead of this one, which is saved first.
  Future<void> showDocument(GnDocument document) async {
    // a PDF being imported has to get in before it can be saved
    await _loading.future;
    if (!mounted || document.path == coreInfo.filePath) return;
    await saveToFile();
    if (!mounted) return;
    final mine = ModalRoute.of(context);
    Navigator.of(context).popUntil((route) => route == mine);
    _replace(GnOpenDocument.routeOf(document), document);
  }

  void _initAsync() async {
    try {
      await _load();
    } finally {
      _loading.complete();
    }
  }

  Future<void> _load() async {
    // its tab is highlighted from the first frame, while the document loads
    if (widget.knownPath case final path?
        when GnOpenTabs.paths.contains(path)) {
      _tabPath = path;
      filenameTextEditingController.text = p.basename(path);
    }

    final filePath = await widget.initialPath;
    filenameTextEditingController.text = p.basename(filePath);

    if (needsNaming) {
      filenameTextEditingController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: filenameTextEditingController.text.length,
      );
    }

    await _loadCoreInfo(filePath);

    if (widget.pdfPath != null) {
      await importPdfFromFilePath(widget.pdfPath!);
    }
    if (widget.imagePath case final image?) {
      final bytes = await File(image).readAsBytes();
      if (!mounted) return;
      await _pickPhotos([_PhotoInfo(bytes, p.extension(image))]);
    }
  }

  Future _loadCoreInfo(String filePath) async {
    coreInfo = await EditorCoreInfo.loadFromFilePath(filePath);
    if (coreInfo.readOnly) {
      log.info('Loaded file as read-only: ${coreInfo.readOnlyReason}');
    }
    if (mounted && filePath != Whiteboard.filePath) {
      _tabPath = coreInfo.filePath;
      GnOpenTabs.open(_tabPath);
      if (!FileManager.doesFileExist(_tabPath + Editor.extension)) {
        GnOpenTabs.blank.add(_tabPath);
      }
    }

    for (int pageIndex = 0; pageIndex < coreInfo.pages.length; pageIndex++) {
      listenToQuillChanges(coreInfo.pages[pageIndex].quill, pageIndex);
    }

    if (coreInfo.isEmpty) {
      createPage(-1);
    } else {
      for (final page in coreInfo.pages) {
        page.backgroundImage?.onMoveImage = onMoveImage;
        page.backgroundImage?.onDeleteImage = onDeleteImage;
        page.backgroundImage?.onMiscChange = autosaveAfterDelay;
        for (final image in page.images) {
          image.onMoveImage = onMoveImage;
          image.onDeleteImage = onDeleteImage;
          image.onMiscChange = autosaveAfterDelay;
        }
      }
    }

    if (currentTool == Tool.textEditing && stows.gnTextLines.value) {
      int pageIndex;
      if (coreInfo.initialPageIndex != null) {
        pageIndex = coreInfo.initialPageIndex!;
      } else {
        pageIndex = 0;
      }
      assert(pageIndex < coreInfo.pages.length);

      quillFocus.value = coreInfo.pages[pageIndex].quill
        ..focusNode.requestFocus();
    }

    if (coreInfo.filePath == Whiteboard.filePath &&
        stows.autoClearWhiteboardOnExit.value &&
        Whiteboard.needsToAutoClearWhiteboard) {
      // clear whiteboard (and add to history)
      clearAllPages();

      // save cleared whiteboard
      await saveToFile();
      Whiteboard.needsToAutoClearWhiteboard = false;
    } else {
      setState(() {});
    }
  }

  void _setState() => setState(() {});

  Keybinding? _ctrlZ, _ctrlY, _ctrlShiftZ;
  void _assignKeybindings() {
    _ctrlZ = Keybinding([
      KeyCode.ctrl,
      KeyCode.from(LogicalKeyboardKey.keyZ),
    ], inclusive: true);
    _ctrlY = Keybinding([
      KeyCode.ctrl,
      KeyCode.from(LogicalKeyboardKey.keyY),
    ], inclusive: true);
    _ctrlShiftZ = Keybinding([
      KeyCode.ctrl,
      KeyCode.shift,
      KeyCode.from(LogicalKeyboardKey.keyZ),
    ], inclusive: true);
    // while typing in a box they belong to the words
    Keybinder.bind(_ctrlZ!, () {
      if (_typing == null) undo();
    });
    Keybinder.bind(_ctrlY!, () {
      if (_typing == null) redo();
    });
    Keybinder.bind(_ctrlShiftZ!, () {
      if (_typing == null) redo();
    });
  }

  void _removeKeybindings() {
    if (_ctrlZ != null) Keybinder.remove(_ctrlZ!);
    if (_ctrlY != null) Keybinder.remove(_ctrlY!);
    if (_ctrlShiftZ != null) Keybinder.remove(_ctrlShiftZ!);
  }

  /// Creates pages until the given page index exists,
  /// plus an extra blank page
  void createPage(int pageIndex) {
    while (pageIndex >= coreInfo.pages.length - 1) {
      // new pages keep the size of the one before
      final page = EditorPage(size: coreInfo.pages.lastOrNull?.size);
      coreInfo.pages.add(page);
      listenToQuillChanges(page.quill, coreInfo.pages.length - 1);
    }
  }

  void removeExcessPages() {
    bool removedAPage = false;

    // remove excess pages if all pages >= this one are empty
    for (int i = coreInfo.pages.length - 1; i >= 1; --i) {
      final thisPage = coreInfo.pages[i];
      final prevPage = coreInfo.pages[i - 1];
      if (thisPage.isDisposable && prevPage.isEmpty) {
        final page = coreInfo.pages.removeAt(i);
        page.dispose();
        removedAPage = true;
      } else {
        break;
      }
    }

    if (removedAPage) {
      // scroll to the last page (only if we're below the last page)

      final scrollY = this.scrollY;
      late final topOfLastPage = -CanvasGestureDetector.getTopOfPage(
        pageIndex: coreInfo.pages.length - 1,
        pages: coreInfo.pages,
        screenWidth: MediaQuery.sizeOf(context).width,
      );
      final bottomOfLastPage = -CanvasGestureDetector.getTopOfPage(
        pageIndex: coreInfo.pages.length,
        pages: coreInfo.pages,
        screenWidth: MediaQuery.sizeOf(context).width,
      );

      if (scrollY < bottomOfLastPage) {
        _transformationController.value = Matrix4.translationValues(
          0,
          // Slight upwards offset so that the page is not flush with the top of the screen
          topOfLastPage + 50,
          0,
        );
      }
    }
  }

  void undo([Historic? historic]) {
    if (historic == null) {
      // what is being typed is a change like any other
      if (_typing != null) setState(_finishTyping);
      if (!history.canUndo) return;

      // if we disabled redo, re-enable it
      if (!history.canRedo) {
        // no redo is possible, so clear the redo stack
        history.clearRedo();
        // don't disable redoing anymore
        history.canRedo = true;
      }

      historic = history.undo();
    }

    switch (historic) {
      case (final HistoricAdd historic):
        for (final stroke in historic.strokes) {
          coreInfo.pages[stroke.pageIndex].strokes.remove(stroke);
        }
        for (final image in historic.images) {
          coreInfo.pages[image.pageIndex].images.remove(image);
        }
        removeExcessPages();

      case (final HistoricDelete historic):
        for (final stroke in historic.strokes) {
          createPage(stroke.pageIndex);
          coreInfo.pages[stroke.pageIndex].insertStroke(stroke);
        }
        for (final image in historic.images) {
          createPage(image.pageIndex);
          coreInfo.pages[image.pageIndex].images.add(image);
          image.newImage = true;
        }

      case (final HistoricPageDelete historic):
        // make sure we already have a (blank/otherwise) page at this index
        createPage(historic.pageIndex - 1);

        // insert the page at the correct index
        coreInfo.pages.insert(historic.pageIndex, historic.page);
        // it is back, so it isn't in the trash
        _trashedPages
            .remove(historic.page)
            ?.then((entry) => entry == null ? null : GnTrash.destroy(entry));

        // fix the page indices of all following pages
        for (int i = historic.pageIndex + 1; i < coreInfo.pages.length; ++i) {
          final page = coreInfo.pages[i];
          page.updatePageIndex(i);
        }

      case (final HistoricMultiplePageDelete historic):
        // make sure we already have a (blank/otherwise) page at this index
        createPage(historic.pageIndex - 1);

        // insert the pages at the correct index
        coreInfo.pages.insertAll(historic.pageIndex, historic.pages);

        // fix the page indices of all following pages
        for (
          var i = historic.pageIndex + historic.pages.length;
          i < coreInfo.pages.length;
          ++i
        ) {
          final page = coreInfo.pages[i];
          page.updatePageIndex(i);
        }

      case (final HistoricPageInsert historic):
        // wherever it has been moved to
        coreInfo.pages.remove(historic.page);
        _renumberPages();

      case (final HistoricMultiplePageInsert historic):
        // remove the page at the given index
        coreInfo.pages.removeRange(
          historic.pageIndex,
          historic.pageIndex + historic.pages.length,
        );

        // fix the page indices of all following pages
        for (var i = historic.pageIndex; i < coreInfo.pages.length; ++i) {
          final page = coreInfo.pages[i];
          page.updatePageIndex(i);
        }

      case (final HistoricMove historic):
        for (final stroke in historic.strokes) {
          stroke.shift(Offset(-historic.offset.left, -historic.offset.top));
          if (historic.pageIndex != historic.prevPageIndex) {
            moveStrokeToPage(
              stroke,
              historic.pageIndex,
              historic.prevPageIndex,
            );
          }
        }
        final select = Select.currentSelect;
        if (select.doneSelecting) {
          select.selectResult.path = select.selectResult.path.shift(
            Offset(-historic.offset.left, -historic.offset.top),
          );
          if (historic.pageIndex != historic.prevPageIndex) {
            select.selectResult.pageIndexStart = historic.prevPageIndex;
            select.selectResult.pageIndex = historic.prevPageIndex;
          }
        }
        for (final image in historic.images) {
          image.dstRect = .fromLTRB(
            image.dstRect.left - historic.offset.left,
            image.dstRect.top - historic.offset.top,
            image.dstRect.right - historic.offset.right,
            image.dstRect.bottom - historic.offset.bottom,
          );
          if (historic.pageIndex != historic.prevPageIndex) {
            moveImageToPage(image, historic.pageIndex, historic.prevPageIndex);
          }
        }

      case (final HistoricQuillChange historic):
        final quill = coreInfo.pages[historic.pageIndex].quill;
        quill.controller.undo();

      case (final HistoricQuillReverseChange historic):
        final quill = coreInfo.pages[historic.pageIndex].quill;
        quill.controller.redo();

      case (final HistoricColorChange historic):
        for (final entry in historic.colorChanges.entries) {
          entry.key.color = entry.value.previous;
        }

      case (final HistoricBackgroundPatternChange historic):
        coreInfo.backgroundPattern = historic.change.previous;

      case (final HistoricTextChange historic):
        historic.box.look = historic.change.previous;

      case (final HistoricReplace historic):
        for (final stroke in historic.added) {
          coreInfo.pages[stroke.pageIndex].strokes.remove(stroke);
        }
        for (final stroke in historic.removed) {
          createPage(stroke.pageIndex);
          coreInfo.pages[stroke.pageIndex].insertStroke(stroke);
        }
        for (final entry in historic.fontSizes.entries) {
          entry.key.fontSize = entry.value.previous;
        }
        for (final entry in historic.imageRects.entries) {
          entry.key.dstRect = entry.value.previous;
        }
        removeExcessPages();
        for (final page in coreInfo.pages) {
          page.redrawStrokes();
        }
    }

    if (historic is! HistoricMove) {
      Select.currentSelect.unselect();
    }

    if (mounted) setState(() {});

    autosaveAfterDelay();
  }

  void redo() {
    if (_typing != null) setState(_finishTyping);
    if (!history.canRedo) return;
    final historic = history.redo();
    if (historic case HistoricPageDelete(:final page)) {
      final index = coreInfo.pages.indexOf(page);
      if (index >= 0) _keepPage(index);
    }
    undo(historic.reverse());
  }

  int? onWhichPageIsFocalPoint(Offset focalPoint) {
    for (int i = 0; i < coreInfo.pages.length; ++i) {
      final renderBox = coreInfo.pages[i].renderBox;
      if (renderBox == null) continue;

      final pageBounds = Offset.zero & coreInfo.pages[i].size;
      if (pageBounds.contains(renderBox.globalToLocal(focalPoint))) {
        return i;
      }
    }
    return null;
  }

  /// The position of the previous draw gesture event.
  /// Used to move a selection.
  Offset previousPosition = .zero;

  /// The total offset of the current move gesture.
  /// Used to record a move in the history.
  Offset moveOffset = .zero;

  var isHovering = true;
  int? dragPageIndex;
  PointerDeviceKind? currentPointerKind;
  double? currentPressure;
  bool isDrawGesture(ScaleStartDetails details) {
    if (coreInfo.readOnly) return false;

    CanvasImage.activeListener
        .notifyListenersPlease(); // un-select active image

    _lastSeenPointerCountTimer?.cancel();
    if (lastSeenPointerCount >= 2) {
      // was a zoom gesture, ignore
      lastSeenPointerCount = lastSeenPointerCount;
      return false;
    } else if (details.pointerCount >= 2) {
      // is a zoom gesture, remove accidental stroke
      if (lastSeenPointerCount == 1 &&
          stows.editorFingerDrawing.value &&
          (currentTool is Pen || currentTool is Eraser)) {
        final item = history.removeAccidentalStroke();
        if (item != null) undo(item);
      }
      lastSeenPointerCount = details.pointerCount;
      return false;
    } else {
      // is a stroke
      lastSeenPointerCount = details.pointerCount;
    }

    // the pencil draws at once after typing that a finger tap started
    if (_toolBeforeTapToType != null &&
        (currentPointerKind == .stylus ||
            currentPointerKind == .invertedStylus)) {
      _backFromTapToType();
    }
    if (currentTool == Tool.textEditing) return false;

    if (!stows.editorFingerDrawing.value &&
        currentPointerKind != .stylus &&
        currentPointerKind != .invertedStylus &&
        currentPressure == null) {
      log.fine('Non-stylus found, rejected stroke');
      return false;
    }

    dragPageIndex = onWhichPageIsFocalPoint(details.focalPoint);
    return dragPageIndex != null;
  }

  static const changePageThreshold = 50.0;

  /// Puts [next] where [previous] is, as a change that can be undone.
  void _swapStroke(EditorPage page, Stroke previous, Stroke next) {
    page.strokes.remove(previous);
    page.insertStroke(next);
    history.recordChange(HistoricReplace(removed: [previous], added: [next]));
  }

  /// Says that a drawing was straightened, and lets it be as it was.
  void _offerOwnStroke(Stroke tidied, Stroke original) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: .floating,
        width: min(360, MediaQuery.sizeOf(context).width - 32),
        duration: const Duration(seconds: 4),
        persist: false,
        content: const Text('Trazo enderezado'),
        action: SnackBarAction(
          label: 'Dejar el mío',
          onPressed: () {
            if (!mounted || tidied.pageIndex >= coreInfo.pages.length) return;
            final page = coreInfo.pages[tidied.pageIndex];
            if (!page.strokes.contains(tidied)) return;
            setState(() => _swapStroke(page, tidied, original));
            page.redrawStrokes();
            autosaveAfterDelay();
          },
        ),
      ),
    );
  }

  /// The tool to take back once what a finger tap started typing is done.
  Tool? _toolBeforeTapToType;

  /// The last change there was when the first finger of a tap came down.
  Historic? _beforeFingers;

  void onFirstFinger() =>
      _beforeFingers = history.canUndo ? history.peekUndo() : null;

  /// Fingers tapped together on the canvas, at [position] of the screen.
  void onFingerTap(int fingers, Offset position) {
    if (coreInfo.readOnly) return;
    if (fingers == 1) return _tapToType(position);

    // the first finger may have left a dot before the others arrived
    history.removeSince(_beforeFingers).forEach(undo);
    if (!stows.gnFingerUndo.value) return;
    if (fingers == 2 && history.canUndo) undo();
    if (fingers == 3 && history.canRedo) redo();
  }

  /// With the pencil only, a finger tap on a page starts typing there.
  void _tapToType(Offset position) {
    final tool = currentTool;
    if (!stows.gnTapToType.value || stows.editorFingerDrawing.value) return;
    if (tool is! Pen && tool is! Eraser) return;
    final index = onWhichPageIsFocalPoint(position);
    if (index == null) return;
    final page = coreInfo.pages[index];
    final at = page.renderBox!.globalToLocal(position);
    // a tap on a picture is for the picture
    if (page.images.any((image) => image.dstRect.contains(at))) return;

    setState(() => currentTool = Tool.textEditing);
    if (stows.gnTextLines.value) {
      quillFocus.value = page.quill..focusNode.requestFocus();
    } else {
      tapPage(index, at);
    }
    _toolBeforeTapToType = tool;
  }

  /// Back to the pen or eraser there was before [_tapToType].
  void _backFromTapToType() {
    final tool = _toolBeforeTapToType;
    _toolBeforeTapToType = null;
    if (tool == null || currentTool != Tool.textEditing) return;
    setState(() => currentTool = tool);
    for (final page in coreInfo.pages) {
      page.quill.focusNode.unfocus();
    }
  }

  void onDrawStart(ScaleStartDetails details) {
    // out of the way while writing
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final page = coreInfo.pages[dragPageIndex!];
    final position = page.renderBox!.globalToLocal(details.focalPoint);
    history.canRedo = false;
    _pieces.clear();
    _offPage = null;
    _nudge = .zero;
    // read while the stroke is drawn, to be ready when the pen lifts
    _lettersUnderStroke =
        currentTool is Highlighter &&
            stows.gnSnapHighlighter.value &&
            page.backgroundImage is PdfEditorImage
        ? _readLetters(page)
        : null;
    if (currentTool is Eraser) _showEraser(page, position);

    if (currentTool is Pen) {
      (currentTool as Pen).onDragStart(
        position,
        page,
        dragPageIndex!,
        currentPressure,
      );
      if (stows.gnDrawAndHold.value &&
          currentTool is! ShapePen &&
          currentTool is! GnShapeTool) {
        _hold.start(details.focalPoint, _straightenHeldStroke);
      } else {
        _hold.cancel();
      }
    } else if (currentTool is Eraser && (currentTool as Eraser).partial) {
      (currentTool as Eraser).rubOut(position, position, page.strokes);
      page.redrawStrokes();
    } else if (currentTool is Eraser) {
      for (final stroke in (currentTool as Eraser).checkForOverlappingStrokes(
        position,
        page.strokes,
      )) {
        page.strokes.remove(stroke);
      }
      removeExcessPages();
    } else if (currentTool is Select) {
      final select = currentTool as Select;
      if (select.doneSelecting &&
          select.selectResult.pageIndex == dragPageIndex! &&
          select.selectResult.path.contains(position)) {
        // drag selection in onDrawUpdate
      } else {
        select.onDragStart(position, dragPageIndex!);
        history.canRedo = true; // selection doesn't affect history
      }
    } else if (currentTool is LaserPointer) {
      (currentTool as LaserPointer).onDragStart(position, page, dragPageIndex!);
    }

    previousPosition = position;
    moveOffset = .zero;

    if (currentTool is! Select) {
      Select.currentSelect.unselect();
    }

    // setState to let canvas know about currentStroke
    setState(() {});
  }

  void onDrawUpdate(ScaleUpdateDetails details) {
    if (dragPageIndex == null) {
      return;
    }
    final page = coreInfo.pages[dragPageIndex!];
    Offset position = page.renderBox!.globalToLocal(details.focalPoint);
    Offset offset = position - previousPosition;

    if (currentTool is Eraser) _showEraser(page, position);

    if (currentTool is Pen) {
      if (_hold.shape == null) {
        _drawOnPage(currentTool as Pen, page, position);
        if (_offPage == null && _pieces.isEmpty) {
          _hold.moved(details.focalPoint);
        }
      } else if (Pen.currentStroke case final stroke?) {
        _hold.resize(stroke, gnClampToPage(position, page.size));
      }
      page.redrawStrokes();
    } else if (currentTool is Eraser && (currentTool as Eraser).partial) {
      (currentTool as Eraser).rubOut(previousPosition, position, page.strokes);
      page.redrawStrokes();
    } else if (currentTool is Eraser) {
      for (final stroke in (currentTool as Eraser).checkForOverlappingStrokes(
        position,
        page.strokes,
      )) {
        page.strokes.remove(stroke);
      }
      page.redrawStrokes();
      removeExcessPages();
    } else if (currentTool is Select) {
      final select = currentTool as Select;
      if (select.doneSelecting) {
        // Between -1 and 1
        int pageOffset = 0;
        if (position.dy > page.size.height + changePageThreshold) {
          // Selection is dragged past the bottom of the original page
          if (coreInfo.pages.length > select.selectResult.pageIndex + 1) {
            offset = Offset(
              offset.dx,
              offset.dy - (page.size.height + changePageThreshold),
            );
            pageOffset = 1;
          }
        } else if (position.dy < -changePageThreshold) {
          // Selection is dragged past the top of the original page
          if (select.selectResult.pageIndex > 0) {
            offset = Offset(
              offset.dx,
              offset.dy + (page.size.height + changePageThreshold),
            );
            pageOffset = -1;
          }
        }
        page.alignGuides = null;
        if (pageOffset == 0 && stows.gnAlignGuides.value) {
          offset = _lineUp(select, page, offset);
        }
        for (final stroke in select.selectResult.strokes) {
          stroke.shift(offset);
        }
        for (final image in select.selectResult.images) {
          image.dstRect = image.dstRect.shift(offset);
        }
        select.selectResult.path = select.selectResult.path.shift(offset);

        if (pageOffset != 0) {
          offset = position - previousPosition;
          selectionOffsetPage(select, pageOffset);
          dragPageIndex = onWhichPageIsFocalPoint(details.focalPoint);

          if (dragPageIndex == null) {
            return;
          }
          final pageNew = coreInfo.pages[dragPageIndex!];
          // Recalculate position according new drag page
          position = pageNew.renderBox!.globalToLocal(details.focalPoint);
          // Recalculate the offset as if the selection were always moving to one page. Important for undo/redo
          offset = Offset(
            offset.dx,
            offset.dy - pageOffset * (page.size.height + changePageThreshold),
          );
          pageNew.redrawStrokes();
        }
      } else {
        select.onDragUpdate(position);
      }
      page.redrawStrokes();
    } else if (currentTool is LaserPointer) {
      (currentTool as LaserPointer).onDragUpdate(position);
      page.redrawStrokes();
    }
    previousPosition = position;
    moveOffset += offset;
  }

  bool moveStrokeToPage(Stroke stroke, int pageIndexOrig, int pageIndexDest) {
    if (pageIndexOrig == pageIndexDest ||
        pageIndexOrig == -1 ||
        pageIndexDest == -1) {
      return false;
    }
    if (pageIndexOrig < 0 || pageIndexOrig > coreInfo.pages.length - 1) {
      return false;
    }
    if (pageIndexDest < 0 || pageIndexDest > coreInfo.pages.length - 1) {
      return false;
    }
    final pageOrig = coreInfo.pages[pageIndexOrig];
    final pageDest = coreInfo.pages[pageIndexDest];

    pageOrig.strokes.remove(stroke);
    stroke.pageIndex = pageIndexDest;
    stroke.page = pageDest;
    pageDest.insertStroke(stroke);
    return true;
  }

  bool moveImageToPage(
    EditorImage image,
    int pageIndexOrig,
    int pageIndexDest,
  ) {
    if (pageIndexOrig == pageIndexDest ||
        pageIndexOrig == -1 ||
        pageIndexDest == -1) {
      return false;
    }
    if (pageIndexOrig < 0 || pageIndexOrig > coreInfo.pages.length - 1) {
      return false;
    }
    if (pageIndexDest < 0 || pageIndexDest > coreInfo.pages.length - 1) {
      return false;
    }
    final pageOrig = coreInfo.pages[pageIndexOrig];
    final pageDest = coreInfo.pages[pageIndexDest];

    pageOrig.images.remove(image);
    image.pageIndex = pageIndexDest;
    pageDest.images.add(image);
    return true;
  }

  void selectionOffsetPage(Select select, int pageOffset) {
    final int oldPage = select.selectResult.pageIndex;
    final int newPage = select.selectResult.pageIndex + pageOffset;
    if (oldPage < 0 || oldPage > coreInfo.pages.length - 1) {
      return;
    }
    if (newPage < 0 || newPage > coreInfo.pages.length - 1) {
      return;
    }
    final strokes = select.selectResult.strokes;
    final images = select.selectResult.images;

    setState(() {
      for (final stroke in strokes) {
        moveStrokeToPage(stroke, oldPage, newPage);
      }
      for (final image in images) {
        moveImageToPage(image, oldPage, newPage);
      }
      select.selectResult.pageIndex += pageOffset;
    });
  }

  void onDrawEnd(ScaleEndDetails details) {
    if (dragPageIndex == null) {
      return;
    }
    final page = coreInfo.pages[dragPageIndex!];
    bool shouldSave = true;
    setState(() {
      if (currentTool is Pen) {
        var newStroke = (currentTool as Pen).onDragEnd();
        final held = _hold.shape;
        _hold.cancel();
        if (held != null) newStroke = held;
        final letters = _lettersUnderStroke;
        _lettersUnderStroke = null;

        // a stroke that left the page came out in pieces: one change for all
        if (_pieces.isNotEmpty) {
          if (newStroke != null && !newStroke.isEmpty) {
            page.insertStroke(newStroke);
            _pieces.add(newStroke);
          }
          createPage(dragPageIndex!);
          history.recordChange(HistoricAdd(strokes: [..._pieces], images: []));
          if (letters != null) {
            unawaited(_snapToText(page, [..._pieces], letters));
          }
          _pieces.clear();
          _offPage = null;
          page.redrawStrokes();
          return;
        }
        _offPage = null;
        if (newStroke == null) return;
        if (newStroke.isEmpty) return;

        // a tachón takes away what it covers, and leaves no ink of its own
        if (held == null &&
            stows.gnScribbleErase.value &&
            currentTool is! Highlighter &&
            currentTool is! ShapePen &&
            currentTool is! GnShapeTool) {
          final scratched = GnScribble.covered(newStroke, page.strokes);
          if (scratched.isNotEmpty) {
            scratched.forEach(page.strokes.remove);
            removeExcessPages();
            history.recordChange(
              HistoricDelete(strokes: scratched, images: []),
            );
            page.redrawStrokes();
            return;
          }
        }

        final tidied =
            held == null &&
                stows.autoStraightenLines.value &&
                currentTool is! ShapePen &&
                currentTool is! GnShapeTool
            ? GnDrawAndHold.tidy(newStroke)
            : null;

        createPage(newStroke.pageIndex);
        page.insertStroke(newStroke);
        history.recordChange(HistoricAdd(strokes: [newStroke], images: []));
        if (letters != null &&
            newStroke is! CircleStroke &&
            newStroke is! RectangleStroke) {
          // onto the words if it runs over some, else tidied like any other
          unawaited(_snapToText(page, [newStroke], letters, otherwise: tidied));
        } else if (tidied != null) {
          // a change of its own, so that undoing it brings the drawing back
          _swapStroke(page, newStroke, tidied);
          _offerOwnStroke(tidied, newStroke);
        }
      } else if (currentTool is Eraser) {
        final eraser = currentTool as Eraser;
        _showEraser(page, null);
        final erased = eraser.onDragEnd();
        final (removed, added) = eraser.takeRubbedOut();
        if (stylusButtonWasPressed || stows.disableEraserAfterUse.value) {
          // restore previous tool
          stylusButtonWasPressed = false;
          currentTool = _lastNonEraserTool;
        }
        if (removed.isNotEmpty) {
          removeExcessPages();
          history.recordChange(HistoricReplace(removed: removed, added: added));
          return;
        }
        if (erased.isEmpty) return;
        history.recordChange(HistoricDelete(strokes: erased, images: []));
      } else if (currentTool is Select) {
        final select = currentTool as Select;
        page.alignGuides = null;
        if (select.doneSelecting) {
          if (moveOffset == .zero) return;
          history.recordChange(
            HistoricMove(
              pageIndex: select.selectResult.pageIndex,
              prevPageIndex: select.selectResult.pageIndexStart!,
              strokes: select.selectResult.strokes,
              images: select.selectResult.images,
              offset: .fromLTRB(
                moveOffset.dx,
                moveOffset.dy,
                moveOffset.dx,
                moveOffset.dy,
              ),
            ),
          );
          select.selectResult.pageIndexStart = select.selectResult.pageIndex;
        } else {
          shouldSave = false;
          // a loop may end right where it began, so it counts either way
          select.onDragEnd(page.strokes, page.images);

          if (select.selectResult.isEmpty) {
            Select.currentSelect.unselect();
          }
          // to show the loop closed and what it picked up
          page.redrawStrokes();
        }
      } else if (currentTool is LaserPointer) {
        shouldSave = false;
        final newStroke = (currentTool as LaserPointer).onDragEnd(
          page.redrawStrokes,
          (Stroke stroke) {
            page.laserStrokes.remove(stroke);
          },
        );
        if (newStroke != null) page.laserStrokes.add(newStroke);
      }
    });

    if (shouldSave) autosaveAfterDelay();
  }

  void onInteractionEnd(ScaleEndDetails details) {
    // reset after 1ms to keep track of the same gesture only
    _lastSeenPointerCountTimer?.cancel();
    _lastSeenPointerCountTimer = Timer(const Duration(milliseconds: 10), () {
      lastSeenPointerCount = 0;
    });
  }

  void updatePointerData(PointerDeviceKind kind, double? pressure) {
    currentPointerKind = kind;
    currentPressure = pressure;
  }

  void onHovering() {
    isHovering = true;
  }

  void onHoveringEnd() {
    isHovering = false;
  }

  void onStylusButtonChanged(bool buttonIsPressed) {
    stylusButtonWasPressed |= buttonIsPressed;

    if (!isHovering) return;
    if (buttonIsPressed) {
      // button pressed while hovering, switch to Eraser
      if (currentTool is! Eraser) {
        currentTool = Eraser();
      }
    } else {
      // button was released while hovering, switch back to non-Eraser
      if (currentTool is Eraser) {
        currentTool = _lastNonEraserTool;
      }
    }

    if (mounted) setState(() {});
  }

  void onMoveImage(EditorImage image, Rect offset) {
    history.recordChange(
      HistoricMove(
        pageIndex: image.pageIndex,
        prevPageIndex: image.pageIndex,
        strokes: [],
        images: [image],
        offset: offset,
      ),
    );
    // setState to update undo button
    setState(() {});
    autosaveAfterDelay();
  }

  void onDeleteImage(EditorImage image) {
    history.recordChange(HistoricDelete(strokes: [], images: [image]));
    setState(() {
      coreInfo.pages[image.pageIndex].images.remove(image);
    });
    autosaveAfterDelay();
  }

  void listenToQuillChanges(QuillStruct quill, int pageIndex) {
    quill.changeSubscription?.cancel();
    quill.changeSubscription = quill.controller.changes.listen((event) {
      final undoRedoButtonsNeedUpdating = !history.canUndo || history.canRedo;
      _addQuillChangeToHistory(
        quill: quill,
        pageIndex: pageIndex,
        event: event,
      );
      createPage(pageIndex); // create empty last page
      if (undoRedoButtonsNeedUpdating) {
        setState(() {});
      }
      autosaveAfterDelay();
    });
    quill.focusNode.addListener(_onQuillFocusChange);
  }

  void _onQuillFocusChange() {
    for (final page in coreInfo.pages) {
      if (!page.quill.focusNode.hasFocus) continue;
      quillFocus.value = page.quill;
    }
  }

  void _addQuillChangeToHistory({
    required QuillStruct quill,
    required int pageIndex,
    required flutter_quill.DocChange event,
  }) {
    final eventWasUndo = quill.controller.hasRedo;
    if (eventWasUndo) return;

    // the change subscription sometimes fires multiple times for the same change
    // so compare the "before" of each change to merge them
    if (history.canUndo && !history.canRedo) {
      final lastChange = history.peekUndo();
      if (lastChange is HistoricQuillChange &&
          lastChange.pageIndex == pageIndex &&
          lastChange.quillChange.before == event.before) {
        // Remove the last change, to be replaced.
        // This only pops it from the list; [this.undo] is not called.
        history.undo();
      }
    }

    history.recordChange(
      HistoricQuillChange(pageIndex: pageIndex, quillChange: event),
    );
  }

  void _refreshCurrentNote() async {
    if (coreInfo.readOnlyReason != .watchingServer) return;
    if (!stows.loggedIn) return;

    final relativeFilePath = coreInfo.filePath;
    assert(relativeFilePath.isNotEmpty, 'Cannot refresh unnamed file');
    final syncFile = await SaberSyncFile.relative(
      relativeFilePath + Editor.extension,
    );

    final bestFile = await SaberSyncInterface.getBestFile(
      syncFile,
      onLocalFileNotFound: .local,
      onEqualFiles: .local,
      preferCache: false,
    );
    if (bestFile != .remote) return;

    late final StreamSubscription<SaberSyncFile> subscription;
    void listener(SaberSyncFile transferred) {
      if (transferred != syncFile) return;
      subscription.cancel();
      _loadCoreInfo(relativeFilePath)
          .then((_) => coreInfo.readOnlyReason = .watchingServer);
    }

    subscription = syncer.downloader.transferStream.listen(listener);

    await syncer.downloader.enqueue(syncFile: syncFile);
    syncer.downloader.bringToFront(syncFile);
  }

  void autosaveAfterDelay() {
    if (history.isCurrentStateSaved) return cancelAutosaveAndMarkSaved();

    late final void Function() callback;

    void startTimer() {
      _delayedSaveTimer?.cancel();
      if (stows.autosaveDelay.value < 0) return;
      _delayedSaveTimer = Timer(
        Duration(milliseconds: stows.autosaveDelay.value),
        callback,
      );
    }

    callback = () {
      if (Pen.currentStroke != null) {
        // don't save yet if the pen is currently drawing
        startTimer();
        return;
      }
      saveToFile();
    };

    savingState.value = .waitingToSave;
    startTimer();
  }

  void cancelAutosaveAndMarkSaved() {
    _delayedSaveTimer?.cancel();
    savingState.value = .saved;
    history.markLastChangeAsSaved();
  }

  Future<void> saveToFile() async {
    if (coreInfo.readOnly) return;

    switch (savingState.value) {
      case .saved:
        // avoid saving if nothing has changed
        return;
      case .saving:
        // avoid saving if already saving
        log.warning('saveToFile() called while already saving');
        return;
      case .waitingToSave:
        // continue
        _delayedSaveTimer?.cancel();
        savingState.value = .saving;
    }
    if (history.isCurrentStateSaved) return cancelAutosaveAndMarkSaved();

    await _renameFileNow();

    final filePath = coreInfo.filePath + Editor.extension;
    final Uint8List bson;
    final OrderedAssetCache assets;
    coreInfo.assetCache.allowRemovingAssets = false;
    try {
      (bson, assets) = coreInfo.saveToBinary(
        currentPageIndex: currentPageIndex,
      );
    } finally {
      coreInfo.assetCache.allowRemovingAssets = true;
    }
    try {
      await Future.wait([
        FileManager.writeFile(filePath, bson, awaitWrite: true),
        for (int i = 0; i < assets.length; ++i)
          assets
              .getBytes(i)
              .then(
                (bytes) => FileManager.writeFile(
                  '$filePath.$i',
                  bytes,
                  awaitWrite: true,
                ),
              ),
        FileManager.removeUnusedAssets(filePath, numAssets: assets.length),
      ]);
      savingState.value = .saved;
      history.markLastChangeAsSaved();
    } catch (e, st) {
      log.severe('Failed to save file: $e', e, st);
      savingState.value = .waitingToSave;
      if (kDebugMode) rethrow;
      return;
    }

    if (!mounted) return;
    final page = coreInfo.pages.first;
    final previewHeight = page.previewHeight(lineHeight: coreInfo.lineHeight);
    final thumbnailSize = Size(720, 720 * previewHeight / page.size.width);
    final thumbnail = await EditorExporter.screenshotPage(
      coreInfo: coreInfo,
      pageIndex: 0,
      rasterizeAllStrokes: true,
      targetSize: thumbnailSize,
      cropHeight: previewHeight,
      pixelRatio: 1,
    );
    final thumbnailPng = await thumbnail.toByteData(format: .png);
    thumbnail.dispose();
    await FileManager.writeFile(
      // Note that this ends with .sbn2.p
      '$filePath.p',
      thumbnailPng!.buffer.asUint8List(),
      awaitWrite: true,
    );
  }

  late final _filenameFormKey = GlobalKey<FormState>();
  late final filenameTextEditingController = TextEditingController();
  Timer? _renameTimer;
  void renameFile([String? _]) {
    _renameTimer?.cancel();
    _renameTimer = Timer(const Duration(seconds: 5), _renameFileNow);
  }

  Future<void> _renameFileNow() async {
    final newName = filenameTextEditingController.text.trim();
    if (newName == coreInfo.fileName) return;

    if (_filenameFormKey.currentState?.validate() ??
        _validateFilenameTextField(newName) == null) {
      coreInfo.filePath = await FileManager.moveFile(
        coreInfo.filePath + Editor.extension,
        newName.trim() + Editor.extension,
      );
      coreInfo.filePath = coreInfo.filePath.substring(
        0,
        coreInfo.filePath.lastIndexOf(Editor.extension),
      );
      needsNaming = false;
      if (_tabPath.isNotEmpty) {
        GnOpenTabs.rename(_tabPath, coreInfo.filePath);
        _tabPath = coreInfo.filePath;
      }
    }

    final actualName = coreInfo.fileName;
    if (actualName != newName) {
      // update text field if renamed differently
      filenameTextEditingController.value = filenameTextEditingController.value
          .copyWith(
            text: actualName,
            selection: TextSelection.fromPosition(
              TextPosition(offset: actualName.length),
            ),
            composing: TextRange.empty,
          );
    }
  }

  String? _validateFilenameTextField(String? newName) {
    if (newName == null) return null;
    return FileManager.validateFilename(newName);
  }

  /// Prompts the user to pick photos from their device.
  /// Returns the number of photos picked.
  ///
  /// If [photoInfos] is provided, it will be used instead of the file picker.
  Future<int> _pickPhotos([
    List<_PhotoInfo>? photoInfos,
    int? pageIndex,
  ]) async {
    if (coreInfo.readOnly) return 0;

    final currentPageIndex = pageIndex ?? this.currentPageIndex;

    photoInfos ??= await _pickPhotosWithFilePicker();
    if (photoInfos.isEmpty) return 0;

    /// Some Android platforms allow selecting a pdf here.
    /// Tell user to use the Import PDF function instead.
    var triedToPickPdf = false;

    final images = <EditorImage>[];
    for (final _PhotoInfo photoInfo in photoInfos) {
      if (photoInfo.extension.toLowerCase() == '.pdf') {
        triedToPickPdf = true;
        continue;
      } else if (photoInfo.extension.toLowerCase() == '.svg') {
        images.add(
          SvgEditorImage(
            id: coreInfo.nextImageId++,
            svgString: utf8.decode(photoInfo.bytes),
            svgFile: null,
            pageIndex: currentPageIndex,
            pageSize: coreInfo.pages[currentPageIndex].size,
            onMoveImage: onMoveImage,
            onDeleteImage: onDeleteImage,
            onMiscChange: autosaveAfterDelay,
            onLoad: () => setState(() {}),
            assetCache: coreInfo.assetCache,
          ),
        );
      } else {
        images.add(
          PngEditorImage(
            id: coreInfo.nextImageId++,
            extension: photoInfo.extension,
            imageProvider: MemoryImage(photoInfo.bytes),
            pageIndex: currentPageIndex,
            pageSize: coreInfo.pages[currentPageIndex].size,
            onMoveImage: onMoveImage,
            onDeleteImage: onDeleteImage,
            onMiscChange: autosaveAfterDelay,
            onLoad: () => setState(() {}),
            assetCache: coreInfo.assetCache,
          ),
        );
      }
    }

    if (images.isNotEmpty) {
      // use the Select tool so that the user can move the new image
      currentTool = Select.currentSelect;

      history.recordChange(HistoricAdd(strokes: const [], images: images));
      createPage(currentPageIndex);
      coreInfo.pages[currentPageIndex].images.addAll(images);
      autosaveAfterDelay();
    }

    if (triedToPickPdf && mounted) {
      await showDialog(
        context: context,
        builder: (context) => AdaptiveAlertDialog(
          title: Text(t.editor.photoPdfError.title),
          content: Text(t.editor.photoPdfError.message),
          actions: [
            CupertinoDialogAction(
              child: Text(t.common.done),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
    }

    return images.length;
  }

  Future<List<_PhotoInfo>> _pickPhotosWithFilePicker() async {
    final List<PlatformFile> files = await FilePicker.pickFiles(
      type: FileType.custom,
      // Taken from
      // https://github.com/brendan-duncan/image/blob/main/doc/formats.md
      // (plus .svg)
      allowedExtensions: [
        'jpg',
        'jpeg',
        'png',
        'gif',
        'tiff',
        'bmp',
        'tga',
        'ico',
        'pvrtc',
        'svg',
        'webp',
        'psd',
        'exr',
      ],
    );
    if (files.isEmpty) return const [];

    return Future.wait([
      for (final file in files)
        () async {
          final extension = p.extension(file.path ?? file.name);
          if (extension.isEmpty) return null;
          final bytes = await file.readAsBytes();
          return _PhotoInfo(bytes, extension);
        }(),
    ]).then((list) => list.nonNulls.toList());
  }

  /// Prompts the user to pick a PDF to import.
  /// Returns whether a PDF was picked.
  Future<bool> importPdf({int? at}) async {
    if (coreInfo.readOnly) return false;
    if (!Editor.canRasterPdf) return false;

    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (file == null) return false;

    return importPdfFromFilePath(file.path!, at: at);
  }

  Future<bool> importPdfFromFilePath(String path, {int? at}) async {
    final pdfDocument = await coreInfo.assetCache.pdfDocumentCache.load(path);
    if (pdfDocument.pages.isEmpty) {
      return false;
    }

    // before the empty page at the end, unless somewhere else was chosen
    final startPageIndex = at ?? coreInfo.pages.length - 1;
    final newPages = <EditorPage>[];

    for (final pdfPage in pdfDocument.pages) {
      assert(pdfPage.pageNumber >= 1, 'pdfrx page numbers start at 1');

      // Resize to a similar size to other pages
      final pageSize = EditorPage.normalizePageSize(
        pdfPage.width,
        pdfPage.height,
      );

      final pageIndex = startPageIndex + newPages.length;
      final page = EditorPage(
        size: pageSize,
        backgroundImage: PdfEditorImage(
          id: coreInfo.nextImageId++,
          pdfBytes: null,
          pdfFile: File(path),
          pdfPage: pdfPage.pageNumber - 1,
          pageIndex: pageIndex,
          pageSize: pageSize,
          naturalSize: pdfPage.size,
          onMoveImage: onMoveImage,
          onDeleteImage: onDeleteImage,
          onMiscChange: autosaveAfterDelay,
          onLoad: () => setState(() {}),
          assetCache: coreInfo.assetCache,
        ),
      );
      coreInfo.pages.insert(pageIndex, page);
      listenToQuillChanges(page.quill, pageIndex);
      newPages.add(page);
    }

    _renumberPages();
    history.recordChange(
      HistoricMultiplePageInsert(pageIndex: startPageIndex, pages: newPages),
    );

    if (mounted) setState(() {});

    autosaveAfterDelay();

    return true;
  }

  Future paste() async {
    /// Maps image formats to their file extension.
    const Map<SimpleFileFormat, String> formats = {
      Formats.jpeg: '.jpeg',
      Formats.png: '.png',
      Formats.gif: '.gif',
      Formats.tiff: '.tiff',
      Formats.bmp: '.bmp',
      Formats.ico: '.ico',
      Formats.svg: '.svg',
      Formats.webp: '.webp',
    };

    final reader = await SystemClipboard.instance?.read();
    if (reader == null) return;

    final List<_PhotoInfo> photoInfos = [];
    final List<ReadProgress> progresses = [];

    for (final format in formats.keys) {
      if (!reader.canProvide(format)) continue;
      final progress = reader.getFile(format, (file) async {
        final builder = BytesBuilder(copy: false);
        await for (final chunk in file.getStream()) {
          builder.add(chunk);
        }

        final bytes = builder.takeBytes();
        if (bytes.isEmpty) {
          log.warning('Pasted empty file: $file (${formats[format]})');
          return;
        }

        final String extension;
        if (file.fileName != null) {
          extension = file.fileName!.substring(file.fileName!.lastIndexOf('.'));
        } else {
          extension = formats[format]!;
        }

        photoInfos.add(_PhotoInfo(bytes, extension));
      });
      if (progress != null) progresses.add(progress);
    }

    while (progresses.isNotEmpty) {
      progresses.removeWhere((progress) => progress.fraction.value == 1);
      await Future.delayed(const Duration(milliseconds: 50));
    }

    await _pickPhotos(photoInfos);
  }

  Future exportAsPdf(BuildContext context) async {
    final pdf = await EditorExporter.generatePdf(coreInfo, context);
    final bytes = await pdf.save();
    if (!context.mounted) return;
    await FileManager.exportFile(
      '${coreInfo.fileName}.pdf',
      bytes,
      context: context,
    );
  }

  /// Exports the current note as an SBA (Saber Archive) file.
  Future exportAsSba(BuildContext context) async {
    final sba = await coreInfo.saveToSba(currentPageIndex: currentPageIndex);
    if (!context.mounted) return;
    await FileManager.exportFile(
      '${coreInfo.fileName}.sba',
      Uint8List.fromList(sba),
      context: context,
    );
  }

  /// Exports the current page as a PNG image file.
  ///
  /// This captures the canvas natively via [EditorExporter.screenshotPage],
  /// which guarantees the correct background color and omits UI elements
  /// like selection bounds or the text cursor. It computes a dynamic [pixelRatio]
  /// to ensure high quality while averting Out-Of-Memory exceptions on large canvases.
  Future exportAsPng(BuildContext context) async {
    final page = coreInfo.pages[currentPageIndex];

    const maxRasterizableSize = 3000.0;
    var targetPixelRatio = maxRasterizableSize / page.size.longestSide;
    if (targetPixelRatio > 1) targetPixelRatio = 1;

    try {
      final image = await EditorExporter.screenshotPage(
        coreInfo: coreInfo,
        pageIndex: currentPageIndex,
        rasterizeAllStrokes: true,
        pixelRatio: targetPixelRatio,
      );
      final pngBytes = await image.toByteData(format: .png);
      image.dispose();

      if (!context.mounted) return;
      await FileManager.exportFile(
        '${coreInfo.fileName}_page_${currentPageIndex + 1}.png',
        pngBytes!.buffer.asUint8List(),
        isImage: true,
        context: context,
      );
    } catch (e, st) {
      log.severe('Failed to export PNG', e, st);
    }
  }

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;

    final Widget canvas = CanvasGestureDetector(
      key: _canvasGestureDetectorKey,
      filePath: coreInfo.filePath,
      isDrawGesture: isDrawGesture,
      onInteractionEnd: onInteractionEnd,
      onDrawStart: onDrawStart,
      onDrawUpdate: onDrawUpdate,
      onDrawEnd: onDrawEnd,
      onHovering: onHovering,
      onHoveringEnd: onHoveringEnd,
      onHoverAt: onHoverAt,
      onFingerTap: onFingerTap,
      onFirstFinger: onFirstFinger,
      onPullNewPage: coreInfo.readOnly
          ? null
          : () => insertPageAfter(coreInfo.pages.length - 1),
      onStylusButtonChanged: onStylusButtonChanged,
      updatePointerData: updatePointerData,
      undo: undo,
      redo: redo,
      pages: coreInfo.pages,
      initialPageIndex: coreInfo.initialPageIndex,
      pageBuilder: pageBuilder,
      isTextEditing: () => currentTool == Tool.textEditing,
      placeholderPageBuilder: (BuildContext context, int pageIndex) {
        return Canvas(
          path: coreInfo.filePath,
          page: coreInfo.pages[pageIndex],
          pageIndex: 0,
          textEditing: false,
          coreInfo: EditorCoreInfo.placeholder,
          currentStroke: null,
          currentStrokeDetectedShape: null,
          currentSelection: null,
          placeholder: true,
          setAsBackground: null,
          currentTool: currentTool,
          currentScale: double.minPositive,
        );
      },
      transformationController: _transformationController,
    );

    final readonlyBanner = ReadOnlyBanner(
      coreInfo.readOnlyReason,
      action: coreInfo.readOnlyReason == .versionTooNew
          ? showVersionTooNewDialog
          : null,
    );

    // Never mounted: it carries the tool state and callbacks to our layout.
    final actions = Toolbar(
      readOnly: coreInfo.readOnly,
      setTool: (tool) {
        if (tool is Eraser && currentTool is Eraser) {
          // setTool(Eraser) is a special case to toggle the eraser on/off
          tool = _lastNonEraserTool;
        }

        currentTool = tool;

        if (tool is Highlighter) {
          Highlighter.currentHighlighter = tool;
        } else if (tool is Pencil) {
          Pencil.currentPencil = tool;
        } else if (tool is Pen) {
          Pen.currentPen = tool;
        }

        if (mounted) setState(() {});
      },
      currentTool: currentTool,
      duplicateSelection: () {
        final select = currentTool as Select;
        if (!select.doneSelecting) return;

        setState(() {
          final page = coreInfo.pages[select.selectResult.pageIndex];
          final strokes = select.selectResult.strokes;
          final images = select.selectResult.images;

          const duplicationFeedbackOffset = Offset(25, -25);

          final duplicatedStrokes = strokes.map((stroke) {
            return stroke.copy()..shift(duplicationFeedbackOffset);
          }).toList();

          final duplicatedImages = images.map((image) {
            final copy = image.copy()..id = coreInfo.nextImageId++;
            return copy
              ..dstRect = copy.dstRect.shift(duplicationFeedbackOffset);
          }).toList();

          page.strokes.addAll(duplicatedStrokes);
          page.images.addAll(duplicatedImages);

          select.selectResult = select.selectResult.copyWith(
            strokes: duplicatedStrokes,
            images: duplicatedImages,
            path: select.selectResult.path.shift(duplicationFeedbackOffset),
          );

          history.recordChange(
            HistoricAdd(strokes: duplicatedStrokes, images: duplicatedImages),
          );
          autosaveAfterDelay();
        });
      },
      deleteSelection: () {
        final select = currentTool as Select;
        if (!select.doneSelecting) {
          return;
        }

        setState(() {
          final page = coreInfo.pages[select.selectResult.pageIndex];
          final strokes = select.selectResult.strokes;
          final images = select.selectResult.images;

          for (final stroke in strokes) {
            page.strokes.remove(stroke);
          }
          for (final image in images) {
            page.images.remove(image);
          }

          select.unselect();

          history.recordChange(
            HistoricDelete(strokes: strokes, images: images),
          );
          autosaveAfterDelay();
        });
      },
      setColor: (color) {
        setState(() {
          stows.recentColors.save(color);

          if (currentTool is Highlighter) {
            (currentTool as Highlighter).color = color.withAlpha(
              Highlighter.alpha,
            );
          } else if (currentTool is Pen) {
            (currentTool as Pen).color = color;
          }
          if (currentTool is Pen) {
            (currentTool as Pen).saveSettings();
          } else if (currentTool is Select) {
            // Changes color of selected strokes
            final select = currentTool as Select;
            if (select.doneSelecting) {
              final strokes = select.selectResult.strokes;

              final colorChanges = <Stroke, Change<Color>>{};
              for (final stroke in strokes) {
                colorChanges[stroke] = Change(
                  previous: stroke.color,
                  current: color,
                );
                stroke.color = color;
              }

              history.recordChange(
                HistoricColorChange(
                  pageIndex: strokes.first.pageIndex,
                  colorChanges: colorChanges,
                ),
              );
              autosaveAfterDelay();
            }
          }
        });
      },
      quillFocus: quillFocus,
      textEditing: currentTool == Tool.textEditing,
      toggleTextEditing: () => setState(() {
        if (currentTool == Tool.textEditing) {
          currentTool = Pen.currentPen;
          for (final page in coreInfo.pages) {
            // unselect text, but maintain cursor position
            page.quill.controller.moveCursorToPosition(
              page.quill.controller.selection.extentOffset,
            );
            page.quill.focusNode.unfocus();
          }
        } else {
          currentTool = Tool.textEditing;
          if (stows.gnTextLines.value) {
            quillFocus.value = coreInfo.pages[currentPageIndex].quill
              ..focusNode.requestFocus();
          }
        }
      }),
      undo: undo,
      isUndoPossible: history.canUndo,
      redo: redo,
      isRedoPossible: history.canRedo,
      toggleFingerDrawing: () {
        stows.editorFingerDrawing.value = !stows.editorFingerDrawing.value;
        lastSeenPointerCount = 0;
      },
      pickPhoto: _pickPhotos,
      paste: paste,
      exportAsSba: exportAsSba,
      exportAsPdf: exportAsPdf,
      exportAsPng: exportAsPng,
    );
    _actions = actions;

    final body = Column(
      children: [
        Expanded(
          child: GnToolLayer(
            onShare: _showShare,
            actions: actions,
            selection: this,
            pageMoved: _transformationController,
            panels: gnPanels,
            pagesPanel: (context) => GnDark(
              child: GnPagesPanel(
                actions: this,
                pageMoved: _transformationController,
                tab: gnPanels.pagesTab,
                onTab: (tab) => setState(() => gnPanels.pagesTab = tab),
              ),
            ),
            onClosePages: _togglePages,
            child: SafeArea(top: false, child: canvas),
          ),
        ),
        _textToolbar(),
        readonlyBanner,
      ],
    );

    return ValueListenableBuilder(
      valueListenable: savingState,
      builder: (context, savingState, child) {
        // don't allow user to go back until saving is done
        return PopScope(
          canPop: savingState == .saved,
          onPopInvokedWithResult: (didPop, _) {
            switch (savingState) {
              case .waitingToSave:
                assert(!didPop);
                saveToFile(); // trigger save now
                snackBarNeedsToSaveBeforeExiting();
              case .saving:
                assert(!didPop);
                snackBarNeedsToSaveBeforeExiting();
              case .saved:
                break;
            }
          },
          child: child!,
        );
      },
      child: Scaffold(
        backgroundColor: GnColors.desk(ColorScheme.of(context)),
        appBar:
            DynamicMaterialApp.isFullscreen &&
                !stows.editorToolbarShowInFullscreen.value
            ? null
            : GnTopBar(
                actions: actions,
                showTitleRow: !DynamicMaterialApp.isFullscreen,
                tabs: _titleRow(),
                onShowPages: _togglePages,
                onAddPage: _showAddPage,
                onMore: _showMenu,
                // the bar changes height when the options row comes or goes
                onToggleOptions: () => setState(gnPanels.toggleOptions),
                onShare: _showShare,
                shareKey: _shareButton,
                panels: gnPanels,
                onPaste: pasteSelection,
                onTextOptions: _applyTextOptions,
                width: MediaQuery.sizeOf(context).width,
              ),
        body: body,
        floatingActionButton:
            (DynamicMaterialApp.isFullscreen &&
                !stows.editorToolbarShowInFullscreen.value)
            ? FloatingActionButton(
                shape: platform.isCupertino ? const CircleBorder() : null,
                onPressed: () {
                  DynamicMaterialApp.setFullscreen(false, updateSystem: true);
                },
                child: const Icon(Icons.fullscreen_exit),
              )
            : null,
      ),
    );
  }

  /// The tabs of the open documents; the current one can be renamed.
  Widget _titleRow() {
    return Align(
      alignment: .bottomLeft,
      child: GnTabBar(
        currentPath: _tabPath,
        onOpen: _openTab,
        onClose: _closeTab,
        onHome: _goHome,
        currentTab: Row(
          children: [
            // only shows up while there is something to save
            SaveIndicator(
              savingState: savingState,
              triggerSave: saveToFile,
              showBack: false,
            ),
            Expanded(
              child: widget.customTitle != null
                  ? Text(widget.customTitle!)
                  : Form(
                      key: _filenameFormKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: TextFormField(
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          isCollapsed: true,
                        ),
                        controller: filenameTextEditingController,
                        onChanged: renameFile,
                        autofocus: needsNaming,
                        validator: _validateFilenameTextField,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// The path this document has among the tabs, or empty if it has none.
  var _tabPath = '';

  Future<void> _openTab(String path) async {
    if (GnOpenTabs.isGone(path)) {
      GnOpenTabs.close(path);
      return;
    }
    await saveToFile();
    if (!mounted) return;
    _replaceWith(path);
  }

  Future<void> _closeTab(String path) async {
    if (path != _tabPath) {
      GnOpenTabs.close(path);
      return;
    }
    await saveToFile();
    if (!mounted) return;
    final next = GnOpenTabs.close(path);
    if (next != null) {
      _replaceWith(next);
    } else {
      _leave();
    }
  }

  Future<void> _goHome() async {
    await saveToFile();
    if (mounted) _leave();
  }

  /// Back to where the editor was opened from, or to the home screen.
  void _leave() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go(HomeRoutes.routes.first.path);
    }
  }

  /// Shows another document in place of this one.
  void _replaceWith(String path) =>
      _replace(RoutePaths.editFilePath(path), (path: path, pdfPath: null));

  void _replace(String route, GnDocument document) {
    if (ModalRoute.of(context)?.settings is Page) {
      context.pushReplacement(route);
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) =>
              Editor(path: document.path, pdfPath: document.pdfPath),
          settings: RouteSettings(name: route),
        ),
      );
    }
  }

  /// The formatting bar shown while typing text.
  Widget _textToolbar() {
    return ValueListenableBuilder(
      valueListenable: quillFocus,
      builder: (context, quill, _) {
        if (quill == null ||
            currentTool != Tool.textEditing ||
            !stows.gnTextLines.value) {
          return const SizedBox.shrink();
        }
        return Material(
          color: ColorScheme.of(context).surface,
          child: flutter_quill.QuillSimpleToolbar(
            controller: quill.controller,
            config: flutter_quill.QuillSimpleToolbarConfig(
              // scrollable on Android and iOS
              multiRowsDisplay: !Platform.isAndroid && !Platform.isIOS,
              showUndo: false,
              showRedo: false,
              showFontSize: false,
              showFontFamily: false,
              showClearFormat: false,
            ),
          ),
        );
      },
    );
  }

  void _togglePages() => setState(gnPanels.togglePages);

  @override
  void showPageMenu(
    BuildContext anchor,
    EditorPage page, {
    bool tools = false,
  }) async {
    final index = coreInfo.pages.indexOf(page);
    if (index < 0) return;
    final action = await showGnDropdown<GnPageAction>(
      anchor,
      builder: (context) => GnPageMenu(
        pageIndex: index,
        pageCount: coreInfo.pages.length,
        bookmarked: page.bookmarked,
        inOutline: page.outlineTitle != null,
        readOnly: coreInfo.readOnly,
        hasBackgroundImage: page.backgroundImage != null,
        hasContent: _kindsOn(page).isNotEmpty,
        canDelete: canDeletePage(index),
        documentIsEmpty: coreInfo.isEmpty,
        watching: stows.loggedIn ? _watchServerTimer?.isActive ?? false : null,
        tools: tools,
        laserInUse: currentTool is LaserPointer,
      ),
    );
    if (action == null || !mounted) return;
    await pageAction(page, action);
  }

  @override
  void showAddPageAtEnd(BuildContext anchor) => _showAddPage(anchor, at: .last);

  @override
  void movePage(EditorPage page, int to) {
    final from = coreInfo.pages.indexOf(page);
    if (coreInfo.readOnly || from < 0 || from == to) return;
    setState(() {
      coreInfo.pages.removeAt(from);
      coreInfo.pages.insert(to, page);
      _renumberPages();
      // there is always a blank page at the end to go on writing
      if (coreInfo.pages.last.isNotEmpty) {
        createPage(coreInfo.pages.length - 1);
      }
      removeExcessPages();
    });
    _marksChanged();
  }

  @override
  void toggleBookmark(EditorPage page) {
    if (coreInfo.readOnly) return;
    setState(() => page.bookmarked = !page.bookmarked);
    _marksChanged();
  }

  @override
  void editOutline(EditorPage page) => unawaited(_editOutline(page));

  @override
  void duplicatePages(Set<EditorPage> pages) {
    // from the end, so the places of the others don't move
    for (var i = coreInfo.pages.length - 1; i >= 0; i--) {
      if (pages.contains(coreInfo.pages[i])) duplicatePage(i);
    }
  }

  @override
  void deletePages(Set<EditorPage> pages) {
    for (var i = coreInfo.pages.length - 1; i >= 0; i--) {
      if (pages.contains(coreInfo.pages[i]) && canDeletePage(i)) deletePage(i);
    }
  }

  /// Asks for the paper of a new page, or of the one at [pageIndex].
  Future<GnPaperChoice?> _askPaper({
    required bool adding,
    required int pageIndex,
    GnInsertAt at = .after,
  }) {
    final page = coreInfo.pages[pageIndex];
    return showDialog<GnPaperChoice>(
      context: context,
      builder: (context) => GnDark(
        child: Dialog(
          alignment: .topRight,
          insetPadding: const .fromLTRB(16, 72, 16, 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: GnPaperPanel(
              adding: adding,
              initialAt: at,
              pattern: coreInfo.backgroundPattern,
              color: coreInfo.backgroundColor,
              pageSize: page.size,
              canResize: adding || page.isEmpty,
              lineHeight: coreInfo.lineHeight,
              lineThickness: coreInfo.lineThickness,
            ),
          ),
        ),
      ),
    );
  }

  /// Template, lines and color belong to the whole document.
  void _applyPaper(GnPaperChoice choice, int pageIndex) {
    // these aren't in the undo history, but must be saved all the same
    if (coreInfo.backgroundColor != choice.color ||
        coreInfo.lineHeight != choice.lineHeight ||
        coreInfo.lineThickness != choice.lineThickness) {
      history.markUnsaved();
    }
    coreInfo.backgroundColor = choice.color;
    coreInfo.lineHeight = choice.lineHeight;
    coreInfo.lineThickness = choice.lineThickness;
    stows.lastLineHeight.value = choice.lineHeight;
    stows.lastLineThickness.value = choice.lineThickness;

    final previous = coreInfo.backgroundPattern;
    if (previous != choice.pattern) {
      coreInfo.backgroundPattern = choice.pattern;
      stows.lastBackgroundPattern.value = choice.pattern;
      history.recordChange(
        HistoricBackgroundPatternChange(
          pageIndex: pageIndex,
          change: Change(previous: previous, current: choice.pattern),
        ),
      );
    }
    autosaveAfterDelay();
  }

  /// Where a new page goes, next to the page at [index].
  int _insertionIndex(GnInsertAt at, int index) => switch (at) {
    .before => index,
    .after => index + 1,
    // before the blank page that is always at the end
    .last => coreInfo.pages.length - (coreInfo.pages.last.isDisposable ? 1 : 0),
  };

  @override
  void scrollToPage(int pageIndex) => CanvasGestureDetector.scrollToPage(
    pageIndex: pageIndex,
    pages: coreInfo.pages,
    screenWidth: MediaQuery.sizeOf(context).width,
    transformationController: _transformationController,
  );

  /// Adds a blank page and goes to it. Returns where it was put.
  int _addPage(GnInsertAt at, int index, Size size) {
    final newIndex = _insertionIndex(at, index);
    insertPageAfter(newIndex - 1, size: size);
    scrollToPage(newIndex);
    return newIndex;
  }

  void _showAddPage(BuildContext anchor, {GnInsertAt at = .after}) async {
    if (coreInfo.readOnly) return;
    final index = currentPageIndex;
    final page = coreInfo.pages[index];
    final choice = await showGnDropdown<GnAddPageChoice>(
      anchor,
      builder: (context) => GnAddPageMenu(
        initialAt: at,
        pattern: coreInfo.backgroundPattern,
        color: coreInfo.backgroundColor,
        pageSize: page.size,
        lineHeight: coreInfo.lineHeight,
        lineThickness: coreInfo.lineThickness,
        canImportPdf: Editor.canRasterPdf,
      ),
    );
    if (choice == null || !mounted || coreInfo.readOnly) return;

    switch (choice.kind) {
      case .current:
        _addPage(choice.at, index, page.size);
      case .templates:
        final paper = await _askPaper(
          adding: true,
          pageIndex: index,
          at: choice.at,
        );
        if (paper == null || !mounted || coreInfo.readOnly) return;
        setState(() => _applyPaper(paper, index));
        _addPage(paper.at, index, paper.size);
      case .image:
        // only add the page once there is something to put on it
        final photos = await _pickPhotosWithFilePicker();
        if (photos.isEmpty || !mounted || coreInfo.readOnly) return;
        await _pickPhotos(photos, _addPage(choice.at, index, page.size));
      case .pdf:
        await importPdf(at: _insertionIndex(choice.at, index));
    }
  }

  void _showChangeTemplate() async {
    if (coreInfo.readOnly) return;
    final index = currentPageIndex;
    final choice = await _askPaper(adding: false, pageIndex: index);
    if (choice == null || !mounted || coreInfo.readOnly) return;

    setState(() {
      _applyPaper(choice, index);
      final page = coreInfo.pages[index];
      if (page.isEmpty && choice.size != page.size) {
        // also resize the blank pages that follow it
        for (var i = index; i < coreInfo.pages.length; i++) {
          final old = coreInfo.pages[i];
          if (!old.isEmpty) continue;
          final resized = EditorPage(
            size: choice.size,
            bookmarked: old.bookmarked,
            outlineTitle: old.outlineTitle,
          );
          coreInfo.pages[i] = resized;
          listenToQuillChanges(resized.quill, i);
        }
        history.markUnsaved();
      }
      autosaveAfterDelay();
    });
  }

  /// The selection, if there is one on an existing page.
  SelectResult? get _selection {
    final select = currentTool;
    if (select is! Select || !select.doneSelecting) return null;
    final result = select.selectResult;
    if (result.pageIndex < 0 || result.pageIndex >= coreInfo.pages.length) {
      return null;
    }
    return result;
  }

  @override
  Rect? get boundsOnScreen {
    final selection = _selection;
    if (selection == null || coreInfo.readOnly) return null;
    final bounds = gnContentBounds(selection.strokes, selection.images);
    final box = coreInfo.pages[selection.pageIndex].renderBox;
    if (bounds == null || box == null || !box.attached) return null;
    return Rect.fromPoints(
      box.localToGlobal(bounds.topLeft),
      box.localToGlobal(bounds.bottomRight),
    );
  }

  @override
  void pickColor() async {
    final selection = _selection;
    if (selection == null || selection.strokes.isEmpty) return;
    final color = await showGnColorPopup(
      context,
      title: 'Color de la selección',
      current: selection.strokes.first.color,
    );
    if (color == null || !mounted || _selection == null) return;
    final colorChanges = <Stroke, Change<Color>>{};
    for (final stroke in selection.strokes) {
      // the highlighter stays see-through
      final next = stroke.toolId == .highlighter
          ? color.withAlpha(Highlighter.alpha)
          : color;
      colorChanges[stroke] = Change(previous: stroke.color, current: next);
      stroke.color = next;
    }
    history.recordChange(
      HistoricColorChange(
        pageIndex: selection.pageIndex,
        colorChanges: colorChanges,
      ),
    );
    setState(() {});
    coreInfo.pages[selection.pageIndex].redrawStrokes();
    autosaveAfterDelay();
  }

  /// Where the copied content came from: only PNG images can go elsewhere.
  static String _clipboardNote = '';

  @override
  void copy() {
    final selection = _selection;
    if (selection == null) return;
    GnClipboard.set(selection.strokes, selection.images);
    _clipboardNote = coreInfo.filePath;
    setState(() {});
  }

  @override
  void cut() {
    if (_selection == null || coreInfo.readOnly) return;
    copy();
    delete();
  }

  @override
  void duplicate() => _actions?.duplicateSelection();

  @override
  void delete() => _actions?.deleteSelection();

  /// The state of the tools, as built last.
  Toolbar? _actions;

  void pasteSelection() {
    if (coreInfo.readOnly || GnClipboard.isEmpty) return;
    final pageIndex = currentPageIndex;
    final page = coreInfo.pages[pageIndex];
    final source = gnContentBounds(GnClipboard.strokes, GnClipboard.images);
    if (source == null) return;

    // in the middle of what is on screen
    final editorBox = context.findRenderObject()! as RenderBox;
    final center =
        page.renderBox?.globalToLocal(
          editorBox.localToGlobal(editorBox.size.center(Offset.zero)),
        ) ??
        page.size.center(Offset.zero);
    final shift =
        Offset(
          center.dx.clamp(0, page.size.width),
          center.dy.clamp(0, page.size.height),
        ) -
        source.center;

    final strokes = [
      for (final stroke in GnClipboard.strokes)
        stroke.scaled(.zero, 1)
          ..page = page
          ..pageIndex = pageIndex
          ..shift(shift),
    ];
    final images = <EditorImage>[
      for (final image in GnClipboard.images)
        if (image is PngEditorImage)
          PngEditorImage(
            id: coreInfo.nextImageId++,
            extension: image.extension,
            imageProvider: image.imageProvider,
            pageIndex: pageIndex,
            pageSize: page.size,
            naturalSize: image.naturalSize,
            srcRect: image.srcRect,
            dstRect: image.dstRect.shift(shift),
            newImage: false,
            onMoveImage: onMoveImage,
            onDeleteImage: onDeleteImage,
            onMiscChange: autosaveAfterDelay,
            onLoad: () => setState(() {}),
            assetCache: coreInfo.assetCache,
          )
        else if (image is TextBoxImage || _clipboardNote == coreInfo.filePath)
          image.copy()
            ..id = coreInfo.nextImageId++
            ..pageIndex = pageIndex
            ..onMoveImage = onMoveImage
            ..onDeleteImage = onDeleteImage
            ..onMiscChange = autosaveAfterDelay
            ..dstRect = image.dstRect.shift(shift),
    ];

    setState(() {
      createPage(pageIndex);
      for (final stroke in strokes) {
        page.insertStroke(stroke);
      }
      page.images.addAll(images);
      history.recordChange(HistoricAdd(strokes: strokes, images: images));

      // leave what was pasted selected, ready to be moved
      currentTool = Select.currentSelect;
      final bounds = gnContentBounds(strokes, images)!.inflate(10);
      Select.currentSelect
        ..selectResult = SelectResult(
          pageIndex: pageIndex,
          pageIndexStart: pageIndex,
          strokes: strokes,
          images: images,
          path: Path()..addRect(bounds),
        )
        ..doneSelecting = true;
    });
    page.redrawStrokes();
    autosaveAfterDelay();
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void saveAsImage() async {
    final selection = _selection;
    if (selection == null) return;
    final bytes = await gnRenderSelection(selection.strokes, selection.images);
    if (bytes == null || !mounted) return;
    await FileManager.exportFile(
      '${p.basename(coreInfo.filePath)}-recorte.png',
      bytes,
      isImage: true,
      context: context,
    );
  }

  @override
  void createSticker() async {
    final selection = _selection;
    if (selection == null) return;
    final bytes = await gnRenderSelection(selection.strokes, selection.images);
    if (bytes == null) return;
    await GnStickerStore.add(bytes, '.png');
    _say('Guardada en tus pegatinas');
  }

  /// What the selection was like when the resize handle was taken.
  ({
    Offset origin,
    Offset grab,
    List<Stroke> strokes,
    List<Stroke> current,
    Map<EditorImage, Rect> images,
    Map<TextBoxImage, double> fontSizes,
    Path path,
  })?
  _resize;

  @override
  void startResize(Offset position) {
    final selection = _selection;
    if (selection == null || coreInfo.readOnly) return;
    final bounds = gnContentBounds(selection.strokes, selection.images);
    final box = coreInfo.pages[selection.pageIndex].renderBox;
    if (bounds == null || box == null) return;
    _resize = (
      origin: bounds.topLeft,
      grab: box.globalToLocal(position),
      strokes: [...selection.strokes],
      current: [...selection.strokes],
      images: {for (final image in selection.images) image: image.dstRect},
      fontSizes: {
        for (final box in selection.images.whereType<TextBoxImage>())
          box: box.fontSize,
      },
      path: selection.path,
    );
  }

  @override
  void updateResize(Offset position) {
    final resize = _resize, selection = _selection;
    if (resize == null || selection == null) return;
    final page = coreInfo.pages[selection.pageIndex];
    final box = page.renderBox;
    if (box == null) return;
    final start = (resize.grab - resize.origin).distance;
    if (start < 1) return;
    final factor =
        ((box.globalToLocal(position) - resize.origin).distance / start).clamp(
          0.2,
          5.0,
        );

    for (var i = 0; i < resize.strokes.length; i++) {
      final scaled = resize.strokes[i].scaled(resize.origin, factor);
      final index = page.strokes.indexOf(resize.current[i]);
      if (index < 0) continue;
      page.strokes[index] = scaled;
      resize.current[i] = scaled;
    }
    selection.strokes
      ..clear()
      ..addAll(resize.current);
    for (final MapEntry(key: box, value: size) in resize.fontSizes.entries) {
      box.fontSize = size * factor;
    }
    for (final MapEntry(key: image, value: rect) in resize.images.entries) {
      image.dstRect = Rect.fromPoints(
        resize.origin + (rect.topLeft - resize.origin) * factor,
        resize.origin + (rect.bottomRight - resize.origin) * factor,
      );
    }
    selection.path = resize.path.transform(
      gnScaleMatrix(resize.origin, factor),
    );
    setState(() {});
    page.redrawStrokes();
  }

  @override
  void endResize() {
    final resize = _resize;
    _resize = null;
    if (resize == null) return;
    history.recordChange(
      HistoricReplace(
        removed: resize.strokes,
        added: resize.current,
        imageRects: {
          for (final MapEntry(key: image, value: rect) in resize.images.entries)
            image: Change(previous: rect, current: image.dstRect),
        },
        fontSizes: {
          for (final MapEntry(key: box, value: size)
              in resize.fontSizes.entries)
            box: Change(previous: size, current: box.fontSize),
        },
      ),
    );
    autosaveAfterDelay();
  }

  /// The box being typed into.
  @override
  TextBoxImage? get typing => _typing;
  TextBoxImage? _typing;

  /// What it was like before; null for a new one.
  GnTextLook? _typingFrom;

  @override
  void tapPage(int pageIndex, Offset position) {
    // the first tap elsewhere only finishes the box in hand
    if (_typing != null) return finishTyping();
    if (coreInfo.readOnly) return;
    final page = coreInfo.pages[pageIndex];
    final fontSize = TextBoxImage.sizes[stows.gnTextSize.value];
    final width = min(TextBoxImage.defaultWidth, page.size.width - 16);
    final box = TextBoxImage(
      id: coreInfo.nextImageId++,
      assetCache: coreInfo.assetCache,
      pageIndex: pageIndex,
      pageSize: page.size,
      onMoveImage: onMoveImage,
      onDeleteImage: onDeleteImage,
      onMiscChange: autosaveAfterDelay,
      // the first line goes where the page was tapped
      position: Offset(
        (position.dx - TextBoxImage.padding).clamp(
          8,
          max(8, page.size.width - width - 8),
        ),
        max(0, position.dy - TextBoxImage.padding - fontSize * 0.625),
      ),
      width: width,
      fontSize: fontSize,
      color: Color(stows.gnTextColor.value),
    );
    setState(() {
      page.images.add(box);
      _typing = box;
      _typingFrom = null;
    });
  }

  @override
  void editBox(TextBoxImage box) {
    if (coreInfo.readOnly) return;
    setState(() {
      _finishTyping();
      _typing = box;
      _typingFrom = box.look;
    });
  }

  @override
  void typed() {
    // not in the undo history until the box is finished, but to be saved
    history.markUnsaved();
    autosaveAfterDelay();
  }

  @override
  void finishTyping() {
    setState(_finishTyping);
    _backFromTapToType();
  }

  /// Keeps what was typed; an empty box goes away.
  void _finishTyping() {
    final box = _typing;
    if (box == null) return;
    final from = _typingFrom;
    _typing = _typingFrom = null;
    if (box.isBlank) {
      coreInfo.pages[box.pageIndex].images.remove(box);
      if (from != null) {
        // emptied: undo brings it back with its old words
        box.look = from;
        history.recordChange(HistoricDelete(strokes: [], images: [box]));
      }
      removeExcessPages();
    } else if (from == null) {
      createPage(box.pageIndex);
      history.recordChange(HistoricAdd(strokes: [], images: [box]));
    } else if (from != box.look) {
      history.recordChange(
        HistoricTextChange(
          box: box,
          change: Change(previous: from, current: box.look),
        ),
      );
    }
    autosaveAfterDelay();
  }

  @override
  void deleteBox(TextBoxImage box) => setState(() {
    // a new box has never been written down, so it just goes
    final isNew = _typing == box && _typingFrom == null;
    if (_typing == box) _typing = _typingFrom = null;
    coreInfo.pages[box.pageIndex].images.remove(box);
    if (!isNew) {
      history.recordChange(HistoricDelete(strokes: [], images: [box]));
    }
    removeExcessPages();
    autosaveAfterDelay();
  });

  @override
  void boxMoved(TextBoxImage box, Rect before) {
    // a new box is written down as it is when finished
    if (_typing == box && _typingFrom == null) return;
    final rect = box.dstRect;
    onMoveImage(
      box,
      Rect.fromLTRB(
        rect.left - before.left,
        rect.top - before.top,
        rect.right - before.right,
        rect.bottom - before.bottom,
      ),
    );
  }

  @override
  void revealBy(double pixels) {
    _transformationController.value = Matrix4.translationValues(0, -pixels, 0)
      ..multiply(_transformationController.value);
  }

  /// The size, color or way of typing was picked in the strip.
  void _applyTextOptions() {
    if (stows.gnTextLines.value) {
      _finishTyping();
      quillFocus.value = coreInfo.pages[currentPageIndex].quill
        ..focusNode.requestFocus();
    } else {
      for (final page in coreInfo.pages) {
        page.quill.focusNode.unfocus();
      }
      if (_typing case final box?) {
        box.fontSize = TextBoxImage.sizes[stows.gnTextSize.value];
        box.color = Color(stows.gnTextColor.value);
        typed();
      }
    }
    setState(() {});
  }

  /// Strokes and images remember their page number,
  /// so update it after adding or removing pages.
  void _renumberPages() {
    for (var i = 0; i < coreInfo.pages.length; i++) {
      coreInfo.pages[i].updatePageIndex(i);
    }
  }

  void _showStickers() async {
    if (coreInfo.readOnly) return;
    final sticker = await showDialog<GnPickedSticker>(
      context: context,
      builder: (context) => const GnDark(
        child: Dialog(
          alignment: .topCenter,
          insetPadding: .fromLTRB(16, 72, 16, 16),
          child: SizedBox(width: 440, child: GnStickerPanel()),
        ),
      ),
    );
    if (sticker == null || !mounted || coreInfo.readOnly) return;

    final page = coreInfo.pages[currentPageIndex];
    final added = await _pickPhotos([
      _PhotoInfo(sticker.bytes, sticker.extension),
    ]);
    if (added == 0 || !mounted) return;

    // in the middle of what is on screen, not in the page's corner
    final editorBox = this.context.findRenderObject()! as RenderBox;
    final screenCenter = editorBox.localToGlobal(
      editorBox.size.center(Offset.zero),
    );
    final center =
        page.renderBox?.globalToLocal(screenCenter) ??
        page.size.center(Offset.zero);
    final halfWidth = sticker.size.width / 2;
    final halfHeight = sticker.size.height / 2;
    setState(() {
      page.images.last.dstRect = .fromCenter(
        center: Offset(
          center.dx.clamp(
            halfWidth,
            max(halfWidth, page.size.width - halfWidth),
          ),
          center.dy.clamp(
            halfHeight,
            max(halfHeight, page.size.height - halfHeight),
          ),
        ),
        width: sticker.size.width,
        height: sticker.size.height,
      );
    });
  }

  final _shareButton = GlobalKey();

  void _showShare() async {
    final anchor = _shareButton.currentContext;
    if (anchor == null) return;
    final action = await showGnDropdown<GnShareAction>(
      anchor,
      // Linux has nowhere to share a file to
      builder: (context) =>
          GnShareMenu(canSend: Theme.of(context).platform != .linux),
    );
    if (action == null || !mounted) return;

    switch (action) {
      case .send:
        final bytes = await _renderPdf();
        if (bytes == null || !mounted) return;
        await FileManager.shareFile('${coreInfo.fileName}.pdf', bytes);
      case .pdf:
        final bytes = await _renderPdf();
        if (bytes == null) return;
        await FileManager.saveFileAs('${coreInfo.fileName}.pdf', bytes);
      case .png:
        await exportAsPng(context);
      case .sba:
        await exportAsSba(context);
    }
  }

  /// Draws the PDF, showing that something is happening: it can take a while.
  Future<Uint8List?> _renderPdf() async {
    if (!mounted) return null;
    final navigator = Navigator.of(context, rootNavigator: true);
    final progress = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          const Center(child: AdaptiveCircularProgressIndicator()),
    );
    unawaited(navigator.push(progress));
    try {
      final pdf = await EditorExporter.generatePdf(coreInfo, context);
      return await pdf.save();
    } finally {
      navigator.removeRoute(progress);
    }
  }

  void _showMenu(BuildContext anchor) =>
      showPageMenu(anchor, coreInfo.pages[currentPageIndex], tools: true);

  /// Does what was chosen for [page] in a menu.
  Future<void> pageAction(EditorPage page, GnPageAction action) async {
    final index = coreInfo.pages.indexOf(page);
    if (index < 0) return;

    switch (action) {
      case .stickers:
        _showStickers();
      case .laser:
        final actions = _actions!;
        if (actions.textEditing) actions.toggleTextEditing();
        actions.setTool(
          currentTool is LaserPointer
              ? Pen.currentPen
              : LaserPointer.currentLaserPointer,
        );
      case .preferences:
        await showGnPreferences(context);
        if (!mounted) return;
        setState(() => lastSeenPointerCount = 0);
      case .bookmark:
        toggleBookmark(page);
      case .outline:
        await _editOutline(page);
      case .duplicate:
        duplicatePage(index);
        scrollToPage(index + 1);
      case .template:
        _showChangeTemplate();
      case .goTo:
        final number = await showGnGoToPageDialog(
          context,
          pageCount: coreInfo.pages.length,
        );
        if (number != null && mounted) scrollToPage(number - 1);
      case .background:
        await _showBackground(page);
      case .deleteItems:
        final kinds = await showGnDeleteItemsDialog(
          context,
          present: _kindsOn(page),
        );
        if (kinds != null && mounted) deletePageItems(page, kinds);
      case .clear:
        deletePageItems(page, GnItemKind.values.toSet());
      case .delete:
        deletePage(index);
      case .clearAll:
        clearAllPages();
      case .watchServer:
        _setWatchingServer(!(_watchServerTimer?.isActive ?? false));
    }
  }

  /// Bookmarks and the outline aren't undone, but must be saved.
  void _marksChanged() {
    history.markUnsaved();
    autosaveAfterDelay();
  }

  Future<void> _editOutline(EditorPage page) async {
    if (coreInfo.readOnly) return;
    final title = await showGnOutlineDialog(
      context,
      title: page.outlineTitle,
      pageNumber: coreInfo.pages.indexOf(page) + 1,
    );
    if (title == null || !mounted || coreInfo.readOnly) return;
    setState(() => page.outlineTitle = title.isEmpty ? null : title);
    _marksChanged();
  }

  static GnItemKind _kindOf(Stroke stroke) =>
      stroke.toolId == .highlighter ? .highlighter : .ink;

  static Set<GnItemKind> _kindsOn(EditorPage page) => {
    for (final stroke in page.strokes) _kindOf(stroke),
    if (page.images.any((image) => image is! TextBoxImage)) .images,
    if (!page.quill.controller.document.isEmpty() ||
        page.images.any((image) => image is TextBoxImage))
      .text,
  };

  /// Deletes everything of these [kinds] from [page].
  void deletePageItems(EditorPage page, Set<GnItemKind> kinds) {
    if (coreInfo.readOnly) return;
    final strokes = [
      for (final stroke in page.strokes)
        if (kinds.contains(_kindOf(stroke))) stroke,
    ];
    final images = <EditorImage>[
      for (final image in page.images)
        if (kinds.contains(
          image is TextBoxImage ? GnItemKind.text : GnItemKind.images,
        ))
          image,
    ];
    final text = page.quill.controller.document;
    final erasesText = kinds.contains(GnItemKind.text) && !text.isEmpty();

    setState(() {
      if (strokes.isNotEmpty || images.isNotEmpty) {
        strokes.forEach(page.strokes.remove);
        images.forEach(page.images.remove);
        history.recordChange(HistoricDelete(strokes: strokes, images: images));
      }
      if (erasesText) {
        // recorded in the history by the listener of the text
        page.quill.controller.replaceText(
          0,
          text.length - 1,
          '',
          const TextSelection.collapsed(offset: 0),
        );
      } else {
        removeExcessPages();
      }
      page.redrawStrokes();
    });
    autosaveAfterDelay();
  }

  Future<void> _showBackground(EditorPage page) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 500),
    builder: (context) => GnBackgroundSheet(
      invert:
          stows.editorAutoInvert.value &&
          GnPaperBrightness.of(context) == .dark,
      coreInfo: coreInfo,
      page: page,
      onChanged: () => setState(_marksChanged),
      onRemove: () => setState(() {
        final image = page.backgroundImage;
        if (image == null) return;
        page.images.add(image);
        page.backgroundImage = null;
        _marksChanged();
      }),
    ),
  );

  void _setWatchingServer(bool watch) {
    if (watch) {
      _watchServerTimer ??= Timer.periodic(
        const Duration(seconds: 5),
        (_) => _refreshCurrentNote(),
      );
      if (coreInfo.readOnlyReason != .watchingServer) {
        assert(coreInfo.readOnlyReason == null);
        coreInfo.readOnlyReason = .watchingServer;
        if (mounted) setState(() {});
      }
    } else {
      _watchServerTimer?.cancel();
      _watchServerTimer = null;
      if (coreInfo.readOnlyReason == .watchingServer) {
        coreInfo.readOnlyReason = null;
        if (mounted) setState(() {});
      }
    }
  }

  void snackBarNeedsToSaveBeforeExiting() {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(t.editor.needsToSaveBeforeExiting)));
  }

  Widget pageBuilder(BuildContext context, int pageIndex) {
    final page = coreInfo.pages[pageIndex];
    final currentStroke = Pen.currentStroke?.pageIndex == pageIndex
        ? Pen.currentStroke
        : null;
    return Canvas(
      path: coreInfo.filePath,
      page: page,
      pageIndex: pageIndex,
      textEditing: currentTool == Tool.textEditing && stows.gnTextLines.value,
      textBoxes:
          currentTool == Tool.textEditing &&
              !stows.gnTextLines.value &&
              !coreInfo.readOnly
          ? this
          : null,
      coreInfo: coreInfo,
      currentStroke: currentStroke,
      currentStrokeDetectedShape:
          currentTool is ShapePen && currentStroke != null
          ? ShapePen.detectedShape
          : null,
      currentSelection: () {
        if (currentTool is! Select) return null;
        final selectResult = (currentTool as Select).selectResult;
        if (selectResult.pageIndex != pageIndex) return null;
        return selectResult;
      }(),
      setAsBackground: (EditorImage image) {
        if (page.backgroundImage != null) {
          // restore previous background image as normal image
          page.images.add(page.backgroundImage!);
        }
        page.images.remove(image);
        page.backgroundImage = image;

        CanvasImage.activeListener
            .notifyListenersPlease(); // un-select active image

        autosaveAfterDelay();
        setState(() {});
      },
      currentTool: currentTool,
      currentScale: _transformationController.value.approxScale,
    );
  }

  void duplicatePage(int pageIndex) => setState(() {
    if (coreInfo.readOnly) return;
    final page = coreInfo.pages[pageIndex];
    final newPage = page.copyWith(
      strokes: page.strokes
          .map((stroke) => stroke.copy()..pageIndex += 1)
          .toList(),
      images: page.images.map((image) => image.copy()..pageIndex += 1).toList(),
      quill: QuillStruct(
        controller: flutter_quill.QuillController(
          document: flutter_quill.Document.fromDelta(
            page.quill.controller.document.toDelta(),
          ),
          selection: const TextSelection.collapsed(offset: 0),
        ),
        focusNode: FocusNode(debugLabel: 'Quill Focus Node'),
      ),
      backgroundImage: page.backgroundImage?.copy()?..pageIndex += 1,
    );
    coreInfo.pages.insert(pageIndex + 1, newPage);
    _renumberPages();
    listenToQuillChanges(newPage.quill, pageIndex + 1);
    history.recordChange(
      HistoricPageInsert(pageIndex: pageIndex + 1, page: newPage),
    );
    autosaveAfterDelay();
  });

  /// The blank page at the end stays.
  bool canDeletePage(int pageIndex) =>
      !(pageIndex == coreInfo.pages.length - 1 &&
          coreInfo.pages[pageIndex].isDisposable);

  /// The copies in the trash of the pages deleted here, to take them out if
  /// the deletion is undone.
  final _trashedPages = <EditorPage, Future<GnTrashEntry?>>{};

  void _keepPage(int pageIndex) {
    _trashedPages[coreInfo.pages[pageIndex]] =
        GnTrash.keepPage(coreInfo, pageIndex).then(
          (entry) => entry,
          onError: (Object e, StackTrace st) {
            log.severe('Failed to keep a deleted page: $e', e, st);
            return null;
          },
        );
  }

  void deletePage(int pageIndex) => setState(() {
    if (coreInfo.readOnly) return;
    _keepPage(pageIndex);
    final page = coreInfo.pages.removeAt(pageIndex);
    createPage(pageIndex - 1);
    _renumberPages();
    history.recordChange(HistoricPageDelete(pageIndex: pageIndex, page: page));
    autosaveAfterDelay();
  });

  void insertPageAfter(int pageIndex, {Size? size}) => setState(() {
    if (coreInfo.readOnly) return;
    final neighbor = coreInfo.pages[max(pageIndex, 0)];
    final page = EditorPage(size: size ?? neighbor.size);
    coreInfo.pages.insert(pageIndex + 1, page);
    _renumberPages();
    listenToQuillChanges(page.quill, pageIndex + 1);
    history.recordChange(
      HistoricPageInsert(pageIndex: pageIndex + 1, page: page),
    );
    autosaveAfterDelay();
  });

  void clearPage(int pageIndex) {
    if (coreInfo.readOnly) return;
    final page = coreInfo.pages[pageIndex];
    setState(() {
      final removedStrokes = page.strokes.toList();
      final removedImages = page.images.toList();
      page.strokes.clear();
      page.images.clear();
      removeExcessPages();
      history.recordChange(
        HistoricDelete(strokes: removedStrokes, images: removedImages),
      );
      autosaveAfterDelay();
    });
  }

  void clearAllPages() {
    if (coreInfo.readOnly) return;
    // everything goes at once, so the note is kept as it was
    if (coreInfo.pages.any(
      (page) => page.strokes.isNotEmpty || page.images.isNotEmpty,
    )) {
      unawaited(
        GnTrash.keepNote(coreInfo).then<void>(
          (_) {},
          onError: (Object e, StackTrace st) =>
              log.severe('Failed to keep the note: $e', e, st),
        ),
      );
    }
    setState(() {
      final removedStrokes = <Stroke>[];
      final removedImages = <EditorImage>[];
      for (final page in coreInfo.pages) {
        removedStrokes.addAll(page.strokes);
        removedImages.addAll(page.images);
        page.strokes.clear();
        page.images.clear();
      }
      removeExcessPages();
      history.recordChange(
        HistoricDelete(strokes: removedStrokes, images: removedImages),
      );
    });
    autosaveAfterDelay();
  }

  Future<void> showVersionTooNewDialog() async {
    final disableReadOnly =
        await showDialog(
          context: context,
          builder: (context) => AdaptiveAlertDialog(
            title: Text(t.editor.versionTooNew.title),
            content: Text(t.editor.versionTooNew.subtitle),
            actions: [
              CupertinoDialogAction(
                child: Text(t.common.cancel),
                onPressed: () => Navigator.pop(context, false),
              ),
              CupertinoDialogAction(
                child: Text(t.editor.versionTooNew.allowEditing),
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ) ??
        false;

    if (!mounted) return;
    if (!disableReadOnly) return;

    if (coreInfo.readOnlyReason == .versionTooNew) {
      coreInfo.readOnlyReason = null;
      if (mounted) setState(() {});
    }
  }

  late int _lastCurrentPageIndex = coreInfo.initialPageIndex ?? 0;

  /// The index of the page that takes up most of the screen.
  @override
  int get currentPageIndex {
    if (!mounted) return _lastCurrentPageIndex;

    final screen = MediaQuery.sizeOf(context);
    final transformation = _transformationController.value;
    final scale = transformation.approxScale;
    final viewTop = -transformation.getTranslation().y / scale;
    final viewHeight =
        _canvasGestureDetectorKey.currentState?.containerBounds.maxHeight ??
        screen.height;

    return _lastCurrentPageIndex = getMostVisiblePage(
      viewTop: viewTop,
      viewBottom: viewTop + viewHeight / scale,
      screenWidth: screen.width,
      pages: coreInfo.pages,
    );
  }

  /// The page with the most of it between [viewTop] and [viewBottom].
  @visibleForTesting
  static int getMostVisiblePage({
    required double viewTop,
    required double viewBottom,
    required double screenWidth,
    required List<EditorPage> pages,
  }) {
    var best = 0;
    var bestShown = 0.0;
    var top = 0.0;
    for (var i = 0; i < pages.length; i++) {
      // where the next page starts
      final bottom = CanvasGestureDetector.getTopOfPage(
        pageIndex: i + 1,
        pages: pages,
        screenWidth: screenWidth,
      );
      final shown = min(bottom, viewBottom) - max(top, viewTop);
      // of two shown alike, the first
      if (shown > bestShown + 0.5) {
        best = i;
        bestShown = shown;
      }
      top = bottom;
    }
    // scrolled past the end
    if (viewTop >= top) return pages.length - 1;
    return best;
  }

  @visibleForTesting
  static int getPageIndexFromScrollPosition({
    required double scrollY,
    required double screenWidth,
    required List<EditorPage> pages,
  }) {
    for (int pageIndex = 0; pageIndex < pages.length; pageIndex++) {
      final bottomOfPage = CanvasGestureDetector.getTopOfPage(
        pageIndex: pageIndex + 1, // top of next page
        pages: pages,
        screenWidth: screenWidth,
      );

      if (scrollY < bottomOfPage) {
        return pageIndex;
      }
    }
    // below the last page
    return pages.length - 1;
  }

  @override
  void dispose() {
    if (onScreen == this) onScreen = null;
    unawaited(_cleanUpAsync());

    DynamicMaterialApp.removeFullscreenListener(_setState);

    _delayedSaveTimer?.cancel();
    _watchServerTimer?.cancel();
    _lastSeenPointerCountTimer?.cancel();
    _hold.cancel();

    _removeKeybindings();

    // manually save pen properties since the listeners don't fire if a property is changed
    stows.lastFountainPenOptions.notifyListeners();
    stows.lastBallpointPenOptions.notifyListeners();
    stows.lastHighlighterOptions.notifyListeners();
    stows.lastPencilOptions.notifyListeners();
    stows.lastShapePenOptions.notifyListeners();

    super.dispose();
  }

  Future<void> _cleanUpAsync() async {
    try {
      if (_renameTimer?.isActive ?? false) {
        _renameTimer!.cancel();
        await _renameFileNow();
        filenameTextEditingController.dispose();
      }
      await saveToFile();
    } finally {
      coreInfo.dispose();
    }
  }
}
