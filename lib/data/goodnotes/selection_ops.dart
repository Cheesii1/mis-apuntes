import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/tools/highlighter.dart';

/// What was copied or cut with the lasso.
abstract class GnClipboard {
  static var strokes = <Stroke>[];
  static var images = <EditorImage>[];

  static bool get isEmpty => strokes.isEmpty && images.isEmpty;

  static void set(List<Stroke> newStrokes, List<EditorImage> newImages) {
    strokes = [for (final stroke in newStrokes) stroke.scaled(.zero, 1)];
    images = [...newImages];
  }

  static void clear() => set(const [], const []);
}

/// The area covered by what is drawn, ignoring the lasso itself.
Rect? gnContentBounds(List<Stroke> strokes, List<EditorImage> images) {
  Rect? bounds;
  void add(Rect rect) =>
      bounds = bounds == null ? rect : bounds!.expandToInclude(rect);

  for (final stroke in strokes) {
    final margin = stroke.options.size / 2;
    add(switch (stroke) {
      RectangleStroke(:final rect) => rect.inflate(margin),
      CircleStroke(:final center, :final radius) => Rect.fromCircle(
        center: center,
        radius: radius + margin,
      ),
      _ => stroke.inkBounds,
    });
  }
  for (final image in images) {
    add(image.dstRect);
  }
  return bounds;
}

/// A picture of the selection on a transparent background, as a PNG.
Future<Uint8List?> gnRenderSelection(
  List<Stroke> strokes,
  List<EditorImage> images,
) async {
  final bounds = gnContentBounds(strokes, images);
  if (bounds == null || bounds.isEmpty) return null;

  final scale = min(2.0, 2000 / bounds.longestSide);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(scale)
    ..translate(-bounds.left, -bounds.top);

  for (final image in images.whereType<PngEditorImage>()) {
    final bytes = await gnImageBytes(image);
    final codec = await ui.instantiateImageCodec(bytes);
    final decoded = (await codec.getNextFrame()).image;
    canvas.drawImageRect(
      decoded,
      Offset.zero & Size(decoded.width.toDouble(), decoded.height.toDouble()),
      image.dstRect,
      Paint()..filterQuality = .medium,
    );
  }

  for (final box in images.whereType<TextBoxImage>()) {
    box.paint(canvas);
  }

  // highlighter below the ink, as on the page
  final ordered = [
    ...strokes.where((stroke) => stroke.toolId == .highlighter),
    ...strokes.where((stroke) => stroke.toolId != .highlighter),
  ];
  for (final stroke in ordered) {
    final color = stroke.toolId == .highlighter
        ? stroke.color.withAlpha(Highlighter.alpha)
        : stroke.color;
    final outline = Paint()
      ..color = color
      ..style = .stroke
      ..strokeWidth = stroke.options.size;
    switch (stroke) {
      case CircleStroke(:final center, :final radius)
          when stroke.lineStyle == .solid:
        canvas.drawCircle(center, radius, outline);
      case RectangleStroke(:final rect) when stroke.lineStyle == .solid:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect,
            Radius.circular(stroke.options.size / 4),
          ),
          outline,
        );
      default:
        canvas.drawPath(stroke.highQualityPath, Paint()..color = color);
    }
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(
    max(1, (bounds.width * scale).ceil()),
    max(1, (bounds.height * scale).ceil()),
  );
  final data = await image.toByteData(format: .png);
  return data?.buffer.asUint8List();
}

Future<Uint8List> gnImageBytes(PngEditorImage image) async {
  final provider = image.imageProvider;
  if (provider is MemoryImage) return provider.bytes;
  if (provider is FileImage) return provider.file.readAsBytes();
  throw UnsupportedError('Unknown image provider: ${provider.runtimeType}');
}

/// The matrix that makes everything [factor] times bigger around [origin].
Float64List gnScaleMatrix(Offset origin, double factor) =>
    Float64List.fromList([
      factor, 0, 0, 0, //
      0, factor, 0, 0, //
      0, 0, 1, 0, //
      origin.dx * (1 - factor), origin.dy * (1 - factor), 0, 1, //
    ]);
