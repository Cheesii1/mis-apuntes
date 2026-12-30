part of 'editor_image.dart';

/// How the words of a text box look.
typedef GnTextLook = ({String text, double fontSize, Color color});

/// Typed text in a box that can be put anywhere on a page.
///
/// It is a kind of image so that it is moved, resized, lassoed, copied, undone
/// and exported like any other. It is as tall as its words.
class TextBoxImage extends EditorImage {
  static const type = '.txt';

  /// The room between the edge of the box and its words.
  static const padding = 8.0;
  static const defaultWidth = 400.0;
  static const minWidth = 60.0;

  /// The small, middle and big sizes of the words, in page units.
  static const sizes = [24.0, 32.0, 48.0];

  String _text;
  double _fontSize;
  Color _color;

  new({
    required super.id,
    required super.assetCache,
    required super.pageIndex,
    required super.pageSize,
    required super.onMoveImage,
    required super.onDeleteImage,
    required super.onMiscChange,
    required Offset position,
    double width = defaultWidth,
    String text = '',
    double fontSize = 32,
    Color color = Colors.black,
  }) : _text = text,
       _fontSize = fontSize,
       _color = color,
       super(extension: type, newImage: false) {
    dstRect = position & Size(width, 0);
  }

  factory fromJson(
    Map<String, dynamic> json, {
    required AssetCache assetCache,
  }) {
    double number(String key, double otherwise) =>
        (json[key] as num?)?.toDouble() ?? otherwise;
    return TextBoxImage(
      id: json['id'] ?? -1,
      assetCache: assetCache,
      pageIndex: json['i'] ?? 0,
      pageSize: .infinite,
      onMoveImage: null,
      onDeleteImage: null,
      onMiscChange: null,
      position: Offset(number('x', 0), number('y', 0)),
      width: number('w', defaultWidth),
      text: json['tx'] as String? ?? '',
      fontSize: number('fs', 32),
      color: Color(switch (json['tc']) {
        final Int64 value => value.toInt(),
        final int value => value,
        _ => 0xFF000000,
      }),
    )..invertible = json['v'] ?? true;
  }

  String get text => _text;
  set text(String value) {
    _text = value;
    dstRect = dstRect;
  }

  double get fontSize => _fontSize;
  set fontSize(double value) {
    _fontSize = value;
    dstRect = dstRect;
  }

  Color get color => _color;
  set color(Color value) {
    _color = value;
    dstRect = dstRect;
  }

  GnTextLook get look => (text: _text, fontSize: _fontSize, color: _color);
  set look(GnTextLook look) {
    _text = look.text;
    _fontSize = look.fontSize;
    _color = look.color;
    dstRect = dstRect;
  }

  bool get isBlank => _text.trim().isEmpty;

  /// The same on screen, while typing and in exports.
  TextStyle get style => TextStyle(
    inherit: false,
    // shipped with the app, so the lines break alike on every device
    fontFamily: 'AtkinsonHyperlegibleNext',
    color: _color,
    fontSize: _fontSize,
    height: 1.25,
    textBaseline: .alphabetic,
    decoration: .none,
  );

  /// Only the width can be chosen: the height follows from the words.
  @override
  set dstRect(Rect rect) {
    final width = max(rect.width, minWidth);
    final painter = _layout(width);
    final height = painter.height + 2 * padding;
    painter.dispose();
    srcRect = Offset.zero & Size(width, height);
    super.dstRect = Rect.fromLTWH(rect.left, rect.top, width, height);
  }

  TextPainter _layout(double width) => TextPainter(
    text: TextSpan(text: _text.isEmpty ? ' ' : _text, style: style),
    textDirection: .ltr,
  )..layout(maxWidth: width - 2 * padding);

  /// The part of the box that has words in it.
  Rect get contentRect {
    final painter = _layout(dstRect.width);
    final size = painter.size;
    painter.dispose();
    return dstRect.topLeft &
        Size(size.width + 2 * padding, size.height + 2 * padding);
  }

  /// Draws the words onto a picture of the page.
  void paint(Canvas canvas) {
    final painter = _layout(dstRect.width)
      ..paint(canvas, dstRect.topLeft + const Offset(padding, padding));
    painter.dispose();
  }

  @override
  Map<String, dynamic> toJson(OrderedAssetCache assets) => {
    ...super.toJson(assets),
    'tx': _text,
    'fs': _fontSize,
    'tc': _color.toARGB32(),
  };

  @override
  Future<void> firstLoad() async {}

  @override
  Future<void> loadIn() async => await super.loadIn();
  @override
  Future<bool> loadOut() async => await super.loadOut();

  @override
  Future<void> precache(BuildContext context) async {}

  @override
  Widget buildImageWidget({
    required BuildContext context,
    required BoxFit? overrideBoxFit,
    required bool isBackground,
    required bool invert,
  }) => InvertWidget(
    invert: invert,
    child: Padding(
      padding: const .all(padding),
      child: Text(_text, style: style, textScaler: TextScaler.noScaling),
    ),
  );

  @override
  TextBoxImage copy() => TextBoxImage(
    id: id,
    assetCache: assetCache,
    pageIndex: pageIndex,
    pageSize: pageSize,
    onMoveImage: onMoveImage,
    onDeleteImage: onDeleteImage,
    onMiscChange: onMiscChange,
    position: dstRect.topLeft,
    width: dstRect.width,
    text: _text,
    fontSize: _fontSize,
    color: _color,
  )..invertible = invertible;
}
