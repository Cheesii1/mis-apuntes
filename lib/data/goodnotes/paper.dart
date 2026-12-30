import 'package:material_ui/material_ui.dart';

/// Paper sizes, in Saber's page units (an A4 page is 1000 wide).
enum PaperSize {
  a3('A3', Size(1414, 1980)),
  a4('A4', Size(1000, 1400)),
  a5('A5', Size(707, 990)),
  a6('A6', Size(500, 700)),
  a7('A7', Size(354, 495)),
  letter('Carta', Size(1028, 1330)),
  tabloid('Tabloide', Size(1330, 2056));

  const PaperSize(this.label, this.portrait);

  final String label;
  final Size portrait;
}

enum PaperColor {
  white('Blanco', Color(0xFFFCFCFC)),
  yellow('Amarillo', Color(0xFFFFF5CC)),
  blue('Azul', Color(0xFFDCEBFA)),
  black('Oscuro', Color(0xFF202020));

  const PaperColor(this.label, this.color);

  final String label;
  final Color color;
}

Size paperSize(PaperSize size, {required bool landscape}) =>
    landscape ? size.portrait.flipped : size.portrait;

/// The paper size and whether it is landscape, or null for other sizes.
(PaperSize, bool)? paperOf(Size page) {
  for (final size in PaperSize.values) {
    if (page == size.portrait) return (size, false);
    if (page == size.portrait.flipped) return (size, true);
  }
  return null;
}

/// The color to draw [ink] with on [paper], so that black writing
/// stays visible on black paper. The stored stroke is not changed.
Color inkOnPaper(Color ink, Color? paper) {
  if (paper == null || paper.computeLuminance() > 0.1) return ink;
  if (ink.computeLuminance() > 0.03) return ink;
  return Colors.white.withValues(alpha: ink.a);
}
