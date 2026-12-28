import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../domain/box/box_geometry.dart';
import '../../domain/box/separate_faces.dart';
import '../../domain/design/design.dart';
import '../../domain/layout/sheet_plan.dart';
import 'piece_painter.dart';

/// Dibuja las hojas. La vista previa y el PDF usan exactamente este código.
class SheetRenderer {
  SheetRenderer(this.net, this.parts, this.design, this.images);
  final BoxNet net;
  final Map<PanelId, FacePart> parts;
  final Design design;
  final Map<String, ui.Image> images;
  final lines = LineStyle();

  FaceShape _shape(String id) {
    final p = net.panel(PanelId.values.byName(id));
    return FaceShape(p.width, p.height, parts[p.id]?.flaps ?? const {});
  }

  (double, double) size(String id) {
    if (id == 'net') return (net.width, net.height);
    final s = _shape(id);
    return (s.width, s.height);
  }

  void paintPiece(Canvas canvas, String id, double k, [LineStyle? style]) {
    final ls = style ?? lines;
    if (id != 'net') {
      paintSeparateFace(canvas, net.panel(PanelId.values.byName(id)),
          _shape(id), design, images, k, ls);
      return;
    }
    for (final p in net.panels) {
      canvas.save();
      canvas.translate(p.minX * k, p.minY * k);
      paintFaceDesign(canvas, p, design, images, k);
      canvas.restore();
    }
    for (final s in net.segments) {
      paintLine(canvas, Offset(s.a.x * k, s.a.y * k),
          Offset(s.b.x * k, s.b.y * k), s.type == LineType.fold, k, ls);
    }
  }

  void paintSheet(Canvas canvas, Sheet sheet, double k) {
    final page = Rect.fromLTWH(0, 0, sheet.width * k, sheet.height * k);
    canvas.save();
    canvas.clipRect(page);
    canvas.drawRect(page, Paint()..color = Colors.white);
    for (final p in sheet.pieces) {
      final (w, h) = size(p.id);
      canvas.save();
      canvas.translate(p.x * k, p.y * k);
      canvas.rotate(p.rot * math.pi / 180);
      canvas.translate(-w * p.scale * k / 2, -h * p.scale * k / 2);
      paintPiece(canvas, p.id, k * p.scale, lines.scaled(1 / p.scale));
      canvas.restore();
    }
    // Regla de control de 10 cm.
    final ruler = Paint()
      ..color = Colors.black
      ..strokeWidth = 0.3 * k;
    final y = (sheet.height - 6) * k;
    canvas.drawLine(Offset(8 * k, y), Offset(108 * k, y), ruler);
    for (var i = 0; i <= 10; i++) {
      final x = (8 + i * 10) * k;
      canvas.drawLine(Offset(x, y - 2 * k), Offset(x, y), ruler);
    }
    final label = TextPainter(
      text: TextSpan(
          text: '10 cm',
          style: TextStyle(color: Colors.black, fontSize: 3 * k)),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(110 * k, y - 3 * k));
    label.dispose();
    canvas.restore();
  }
}
