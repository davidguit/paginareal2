/// Modelo 3D por bisagras. Dart puro, en mm. Origen: esquina del frente;
/// z crece hacia dentro de la caja.
library;

import 'dart:math' as math;
import 'box_geometry.dart';
import 'separate_faces.dart';

typedef P3 = ({double x, double y, double z});

class Part {
  Part(this.id, this.face, this.points,
      {this.parent, this.hinge, this.design, this.from = 0, this.to = 1});
  final String id;
  final PanelId face; // cara a la que pertenece
  final List<Pt> points; // en el plano abierto
  final Part? parent;
  final (Pt, Pt)? hinge; // arista compartida con [parent]
  final PanelId? design; // de dónde sale su textura
  final double from, to; // tramo del armado en que dobla

  bool get isFlap => id != face.name;

  Pt get center => (
        x: points.fold(0.0, (s, p) => s + p.x) / points.length,
        y: points.fold(0.0, (s, p) => s + p.y) / points.length,
      );

  /// Posición de un punto del plano; [t] 0 abierto, 1 armado.
  /// [folds] fija el doblez de piezas concretas.
  P3 fold(Pt p, double t, [Map<String, double> folds = const {}]) {
    var point = (x: p.x, y: p.y, z: 0.0);
    for (Part? part = this; part != null; part = part.parent) {
      final edge = part.hinge;
      if (edge == null) continue;
      final progress = folds[part.id] ??
          ((t - part.from) / (part.to - part.from)).clamp(0.0, 1.0);
      final (a, b) = edge;
      final length = math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2));
      var nx = (b.y - a.y) / length, ny = -(b.x - a.x) / length;
      final c = part.center;
      if ((c.x - a.x) * nx + (c.y - a.y) * ny < 0) {
        nx = -nx;
        ny = -ny;
      }
      final angle = progress * math.pi / 2;
      final s = (point.x - a.x) * nx + (point.y - a.y) * ny;
      final turned = s * math.cos(angle) - point.z * math.sin(angle);
      point = (
        x: point.x + nx * (turned - s),
        y: point.y + ny * (turned - s),
        z: s * math.sin(angle) + point.z * math.cos(angle),
      );
    }
    return point;
  }
}

/// Las seis caras y exactamente las pestañas elegidas en [chosen].
List<Part> buildModel(
    double w, double h, double d, Map<PanelId, FacePart> chosen) {
  final parts = <Part>[];
  Part face(PanelId id, double x, double y, double fw, double fh,
      {Part? parent, (Pt, Pt)? hinge, double from = 0, double to = 0.5}) {
    final part = Part(
        id.name,
        id,
        [
          (x: x, y: y),
          (x: x + fw, y: y),
          (x: x + fw, y: y + fh),
          (x: x, y: y + fh)
        ],
        parent: parent,
        hinge: hinge,
        design: id,
        from: from,
        to: to);
    parts.add(part);
    final shape = FaceShape(fw, fh, chosen[id]?.flaps ?? const {});
    final lid = id == PanelId.top || id == PanelId.bottom;
    for (final MapEntry(key: side, value: tab) in shape.tabs.entries) {
      final points = [for (final p in tab) (x: p.x + x, y: p.y + y)];
      parts.add(Part('${id.name}_${side.name}', id, points,
          parent: part,
          hinge: (points.first, points.last),
          design: flapPanels[(id, side)],
          from: lid ? 0.6 : 0.5,
          to: lid ? 0.75 : 0.65));
    }
    return part;
  }

  final front = face(PanelId.front, 0, 0, w, h);
  final right = face(PanelId.right, w, 0, d, h,
      parent: front, hinge: ((x: w, y: 0), (x: w, y: h)));
  final back = face(PanelId.back, w + d, 0, w, h,
      parent: right, hinge: ((x: w + d, y: 0), (x: w + d, y: h)));
  face(PanelId.left, 2 * w + d, 0, d, h,
      parent: back, hinge: ((x: 2 * w + d, y: 0), (x: 2 * w + d, y: h)));
  face(PanelId.top, 0, -d, w, d,
      parent: front,
      hinge: ((x: 0, y: 0), (x: w, y: 0)),
      from: 0.8,
      to: 1);
  face(PanelId.bottom, w + d, h, w, d,
      parent: back,
      hinge: ((x: w + d, y: h), (x: 2 * w + d, y: h)),
      from: 0.65,
      to: 0.8);
  return parts;
}
