/// Caras separadas con pestañas elegidas por el usuario. Dart puro, en mm.
library;

import 'dart:math' as math;
import 'box_geometry.dart';

enum Side { top, right, bottom, left }

const mainFaces = [
  PanelId.front,
  PanelId.right,
  PanelId.back,
  PanelId.left,
  PanelId.top,
  PanelId.bottom,
];

class FacePart {
  const FacePart({this.included = true, this.flaps = const {}});
  final bool included;
  final Map<Side, double> flaps; // lado -> largo de la pestaña

  FacePart copyWith({bool? included, Map<Side, double>? flaps}) => FacePart(
      included: included ?? this.included, flaps: flaps ?? this.flaps);

  Map<String, dynamic> toJson() => {
        'on': included,
        'flaps': {for (final e in flaps.entries) e.key.name: e.value},
      };

  factory FacePart.fromJson(Map<String, dynamic> j) => FacePart(
        included: j['on'] as bool,
        flaps: {
          for (final e in (j['flaps'] as Map<String, dynamic>).entries)
            Side.values.byName(e.key): (e.value as num).toDouble()
        },
      );
}

/// Contorno de una cara con sus pestañas. Origen arriba a la izquierda.
class FaceShape {
  FaceShape(double w, double h, Map<Side, double> flaps)
      : left = flaps[Side.left] ?? 0,
        top = flaps[Side.top] ?? 0,
        width = w + (flaps[Side.left] ?? 0) + (flaps[Side.right] ?? 0),
        height = h + (flaps[Side.top] ?? 0) + (flaps[Side.bottom] ?? 0) {
    final x0 = left, y0 = top, x1 = left + w, y1 = top + h;
    final corners = <Pt>[
      (x: x0, y: y0),
      (x: x1, y: y0),
      (x: x1, y: y1),
      (x: x0, y: y1),
    ];
    // Dirección hacia fuera de cada lado, en el orden de Side.
    const out = [(0.0, -1.0), (1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)];
    for (final side in Side.values) {
      final a = corners[side.index], b = corners[(side.index + 1) % 4];
      final d = flaps[side];
      if (d == null) {
        cuts.add((a, b));
        continue;
      }
      final length = side.index.isEven ? w : h;
      final c = math.min(d, length * 0.15);
      final ux = (b.x - a.x) / length, uy = (b.y - a.y) / length;
      final (ox, oy) = out[side.index];
      final p = (x: a.x + ux * c + ox * d, y: a.y + uy * c + oy * d);
      final q = (x: b.x - ux * c + ox * d, y: b.y - uy * c + oy * d);
      cuts.addAll([(a, p), (p, q), (q, b)]);
      folds.add((a, b));
      tabs[side] = [
        for (final v in [a, p, q, b]) (x: v.x - left, y: v.y - top)
      ];
    }
  }

  final double left, top, width, height;
  final cuts = <(Pt, Pt)>[];
  final folds = <(Pt, Pt)>[];
  final tabs = <Side, List<Pt>>{}; // relativas a la esquina de la cara
}

/// Pestañas en estas posiciones conservan su diseño guardado.
const flapPanels = <(PanelId, Side), PanelId>{
  (PanelId.front, Side.left): PanelId.glue,
  (PanelId.top, Side.top): PanelId.topTuck,
  (PanelId.bottom, Side.bottom): PanelId.bottomTuck,
  (PanelId.right, Side.top): PanelId.dustTopRight,
  (PanelId.left, Side.top): PanelId.dustTopLeft,
  (PanelId.right, Side.bottom): PanelId.dustBottomRight,
  (PanelId.left, Side.bottom): PanelId.dustBottomLeft,
};
