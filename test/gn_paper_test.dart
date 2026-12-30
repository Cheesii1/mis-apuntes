import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/goodnotes/paper.dart';

void main() {
  test('paper sizes in page units, portrait and landscape', () {
    expect(paperSize(.a4, landscape: false), const Size(1000, 1400));
    expect(paperSize(.a4, landscape: true), const Size(1400, 1000));
    expect(paperSize(.a5, landscape: false), const Size(707, 990));
    expect(paperSize(.letter, landscape: false), const Size(1028, 1330));
  });

  test('recognises the paper size and orientation of a page', () {
    expect(paperOf(const Size(1400, 1000)), (PaperSize.a4, true));
    expect(paperOf(const Size(707, 990)), (PaperSize.a5, false));
    expect(paperOf(const Size(640, 480)), isNull);
  });

  test('black ink turns white on black paper only', () {
    final black = PaperColor.black.color;
    expect(inkOnPaper(const Color(0xFF000000), black), const Color(0xFFFFFFFF));
    expect(inkOnPaper(const Color(0xFF0000FF), black), const Color(0xFF0000FF));
    expect(
      inkOnPaper(const Color(0xFF000000), PaperColor.white.color),
      const Color(0xFF000000),
    );
    expect(inkOnPaper(const Color(0xFF000000), null), const Color(0xFF000000));
  });
}
