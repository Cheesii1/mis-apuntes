import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:saber/data/goodnotes/smart_highlight.dart';

/// The letters of [text] written from (100, [top]): 10 wide and 12 tall.
List<GnLetter> line(String text, double top) => [
  for (var i = 0; i < text.length; i++)
    (char: text[i], rect: Rect.fromLTWH(100 + i * 10, top, 10, 12)),
  (char: '\n', rect: Rect.zero),
];

void main() {
  // "hola" 100–140, "mundo" 150–200; a second line under it
  final letters = [...line('hola mundo', 100), ...line('adios luna', 116)];

  List<Offset> drag(Offset from, Offset to) => [from, to];

  test('a stroke inside a word marks the whole word', () {
    final marks = gnSmartHighlight(
      drag(const Offset(162, 106), const Offset(188, 107)),
      letters,
    );
    expect(marks, hasLength(1));
    expect(marks.single.left, 150);
    expect(marks.single.right, 200);
    expect(marks.single.centerY, 106);
    expect(marks.single.height, closeTo(13.2, 0.01));
  });

  test('a stroke over two words marks them and the space between', () {
    final marks = gnSmartHighlight(
      drag(const Offset(115, 108), const Offset(185, 105)),
      letters,
    );
    expect(marks.single.left, 100);
    expect(marks.single.right, 200);
  });

  test('barely touching the next word leaves it out', () {
    final marks = gnSmartHighlight(
      drag(const Offset(102, 106), const Offset(152, 106)),
      letters,
    );
    expect(marks.single.right, 140);
  });

  test('a stroke a little low still marks its own line only', () {
    final marks = gnSmartHighlight(
      drag(const Offset(100, 112), const Offset(200, 113)),
      letters,
    );
    expect(marks, hasLength(1));
    expect(marks.single.centerY, 106);
  });

  test('a zigzag over two lines marks both', () {
    final marks = gnSmartHighlight(const [
      Offset(100, 106),
      Offset(200, 106),
      Offset(100, 122),
      Offset(200, 122),
    ], letters);
    expect([for (final mark in marks) mark.centerY], [106, 122]);
  });

  test('a stroke away from the text is left alone', () {
    expect(
      gnSmartHighlight(
        drag(const Offset(100, 300), const Offset(200, 300)),
        letters,
      ),
      isEmpty,
    );
    // mostly off it too: it starts on a word and wanders off
    expect(
      gnSmartHighlight(
        drag(const Offset(180, 106), const Offset(500, 300)),
        letters,
      ),
      isEmpty,
    );
  });

  test('a line down the side marks nothing', () {
    expect(
      gnSmartHighlight(
        drag(const Offset(96, 80), const Offset(97, 140)),
        letters,
      ),
      isEmpty,
    );
  });

  test('two columns are two lines', () {
    final columns = [
      ...line('izquierda', 100).take(9),
      ...[
        for (var i = 0; i < 7; i++)
          (char: 'derecha'[i], rect: Rect.fromLTWH(300 + i * 10, 100, 10, 12)),
      ],
    ];
    final marks = gnSmartHighlight(
      drag(const Offset(310, 106), const Offset(360, 106)),
      columns,
    );
    expect(marks.single.left, 300);
    expect(marks.single.right, 370);
  });
}
