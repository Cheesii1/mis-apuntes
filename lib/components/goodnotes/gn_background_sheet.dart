import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_background_preview.dart';
import 'package:saber/components/canvas/canvas_image_dialog.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/i18n/extensions/box_fit_localized.dart';
import 'package:saber/i18n/strings.g.dart';

/// How the picture or PDF page behind the writing is placed.
class GnBackgroundSheet extends StatefulWidget {
  const new({
    super.key,
    required this.invert,
    required this.coreInfo,
    required this.page,
    required this.onChanged,
    required this.onRemove,
  });

  final bool invert;
  final EditorCoreInfo coreInfo;
  final EditorPage page;
  final VoidCallback onChanged;

  /// Turns the background back into an ordinary picture.
  final VoidCallback onRemove;

  @override
  State<GnBackgroundSheet> createState() => _GnBackgroundSheetState();
}

class _GnBackgroundSheetState extends State<GnBackgroundSheet> {
  static const _fits = <BoxFit>[.fill, .cover, .contain];

  @override
  Widget build(BuildContext context) {
    final image = widget.page.backgroundImage;
    if (image == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const .all(16),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        children: [
          Text(
            t.editor.menu.backgroundImageFit,
            style: TextTheme.of(context).titleMedium,
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: .horizontal,
            child: Row(
              spacing: 8,
              children: [
                for (final fit in _fits)
                  InkWell(
                    borderRadius: const .all(.circular(8)),
                    onTap: () => setState(() {
                      image.backgroundFit = fit;
                      widget.onChanged();
                    }),
                    child: Column(
                      spacing: 4,
                      children: [
                        CanvasBackgroundPreview(
                          selected: image.backgroundFit == fit,
                          invert: widget.invert,
                          backgroundColor:
                              widget.coreInfo.backgroundColor ??
                              InnerCanvas.defaultBackgroundColor,
                          backgroundPattern: widget.coreInfo.backgroundPattern,
                          backgroundImage: image,
                          overrideBoxFit: fit,
                          pageSize: widget.page.size,
                          lineHeight: widget.coreInfo.lineHeight,
                          lineThickness: widget.coreInfo.lineThickness,
                        ),
                        Text(fit.localizedName),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          CanvasImageDialog(
            filePath: widget.coreInfo.filePath,
            image: image,
            redrawImage: () => setState(widget.onChanged),
            isBackground: true,
            toggleAsBackground: () {
              widget.onRemove();
              Navigator.of(context).pop();
            },
            singleRow: true,
          ),
        ],
      ),
    );
  }
}
