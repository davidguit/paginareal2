import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart' show Offset;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../domain/box/box_geometry.dart';
import '../../domain/design/design.dart';
import '../../domain/layout/sheet_layout.dart';
import '../../domain/box/separate_faces.dart';
import 'piece_painter.dart';

const netId = 'net';
const rulerSpace = 10.0; // franja inferior para la regla de control

class PdfExporter {
  PdfExporter(this.net, this.design, this.images, this.dpi, this.parts, [this.lines]);
  final LineStyle? lines;
  final Map<PanelId, FacePart> parts;
  final BoxNet net;
  final Design design;
  final Map<String, ui.Image> images;
  final double dpi;

  FaceShape _shape(Panel p) =>
      FaceShape(p.width, p.height, parts[p.id]?.flaps ?? const {});

  void _piece(ui.Canvas canvas, String id, double k) {
    Offset at(Pt p) => Offset(p.x * k, p.y * k);
    if (id == netId) {
      for (final p in net.panels) {
        canvas.save();
        canvas.translate(p.minX * k, p.minY * k);
        paintFaceDesign(canvas, p, design, images, k);
        canvas.restore();
      }
      for (final s in net.segments) {
        paintLine(canvas, at(s.a), at(s.b), s.type == LineType.fold, k, lines);
      }
    } else {
      final p = net.panels.firstWhere((p) => p.id.name == id);
      paintSeparateFace(canvas, p, _shape(p), design, images, k, lines);
    }
  }

  Future<Uint8List> _raster(Placement t) async {
    final k = dpi / 25.4;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.translate(-t.sx * k, -t.sy * k);
    if (t.rotated) {
      final height = t.id == netId
          ? net.height
          : _shape(net.panels.firstWhere((p) => p.id.name == t.id)).height;
      canvas.translate(height * k, 0);
      canvas.rotate(math.pi / 2);
    }
    _piece(canvas, t.id, k);
    final picture = recorder.endRecording();
    final image =
        await picture.toImage((t.w * k).round(), (t.h * k).round());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return data!.buffer.asUint8List();
  }

  Future<Uint8List> build(List<List<Placement>> pages,
      {required double width,
      required double height,
      required double margin}) async {
    const mm = PdfPageFormat.mm;
    final doc = pw.Document();
    for (var n = 0; n < pages.length; n++) {
      final children = <pw.Widget>[];
      for (final t in pages[n]) {
        children.add(pw.Positioned(
          left: (margin + t.x) * mm,
          top: (margin + t.y) * mm,
          child: pw.Image(pw.MemoryImage(await _raster(t)),
              width: t.w * mm, height: t.h * mm, fit: pw.BoxFit.fill),
        ));
      }
      final parts = pages[n].map((t) => t.part).join(' ');
      children.add(pw.Positioned(
        left: margin * mm,
        top: (height - margin - rulerSpace + 2) * mm,
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                  width: 100 * mm,
                  height: 2 * mm,
                  decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5))),
              pw.Text(
                  'Regla: 10 cm. Imprimir al 100 %.  Hoja ${n + 1}/${pages.length} $parts',
                  style: const pw.TextStyle(fontSize: 7)),
            ]),
      ));
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat(width * mm, height * mm),
        margin: pw.EdgeInsets.zero,
        build: (_) =>
            pw.SizedBox.expand(child: pw.Stack(children: children)),
      ));
    }
    return doc.save();
  }
}
