import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart' show Colors, Offset, Size;
import '../../domain/box/box_geometry.dart';
import '../../domain/box/separate_faces.dart';
import '../../domain/design/design.dart';
import '../editor/face_painter.dart';

/// Dibuja el diseño de una cara con su esquina en el origen. [k] = px por mm.
void paintFaceDesign(ui.Canvas canvas, Panel p, Design design,
        Map<String, ui.Image> images, double k) =>
    FacePainter(
      panel: p,
      items: design[p.id.name] ?? const [],
      background: design['bg:${p.id.name}']?.firstOrNull,
      images: images,
      origin: Offset.zero,
      k: k,
      selected: null,
      grid: false,
      guideX: null,
      guideY: null,
      keepRatio: true,
      export: true,
    ).paint(canvas, Size(p.width * k, p.height * k));

/// Color y grosor (mm en el papel) de las líneas de corte y de doblez.
class LineStyle {
  int cut = Colors.red.toARGB32(), fold = Colors.blue.toARGB32();
  double cutWidth = 0.25, foldWidth = 0.25;

  LineStyle scaled(double f) => LineStyle()
    ..cut = cut
    ..fold = fold
    ..cutWidth = cutWidth * f
    ..foldWidth = foldWidth * f;
}

void paintLine(ui.Canvas canvas, Offset a, Offset b, bool fold, double k,
    [LineStyle? style]) {
  final s = style ?? LineStyle();
  final paint = ui.Paint()
    ..color = ui.Color(fold ? s.fold : s.cut)
    ..strokeWidth = math.max(0.5, (fold ? s.foldWidth : s.cutWidth) * k);
  final length = (b - a).distance;
  if (!fold || length == 0) {
    canvas.drawLine(a, b, paint);
    return;
  }
  final dir = (b - a) / length;
  for (var d = 0.0; d < length; d += 5 * k) {
    canvas.drawLine(a + dir * d, a + dir * math.min(d + 3 * k, length), paint);
  }
}

/// Cara separada: diseño, pestañas, cortes y dobleces.
void paintSeparateFace(ui.Canvas canvas, Panel p, FaceShape shape,
    Design design, Map<String, ui.Image> images, double k,
    [LineStyle? style]) {
  Offset at(Pt pt) => Offset(pt.x * k, pt.y * k);
  canvas.save();
  canvas.translate(shape.left * k, shape.top * k);
  paintFaceDesign(canvas, p, design, images, k);
  canvas.restore();
  for (final (a, b) in shape.cuts) {
    paintLine(canvas, at(a), at(b), false, k, style);
  }
  for (final (a, b) in shape.folds) {
    paintLine(canvas, at(a), at(b), true, k, style);
  }
}
