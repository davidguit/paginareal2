/// Geometría de caja con solapas invertidas (reverse tuck). Dart puro, en mm.
/// No compensa el grosor del cartón. Origen arriba a la izquierda, y hacia abajo.
library;

import 'dart:math' as math;
import 'separate_faces.dart';

typedef Pt = ({double x, double y});

enum LineType { cut, fold }

enum PanelId {
  front('Frente'),
  right('Lateral der.'),
  back('Reverso'),
  left('Lateral izq.'),
  top('Tapa'),
  bottom('Base'),
  topTuck('Pestaña'),
  bottomTuck('Pestaña'),
  dustTopRight('Pestaña'),
  dustTopLeft('Pestaña'),
  dustBottomRight('Pestaña'),
  dustBottomLeft('Pestaña'),
  glue('Pestaña');

  const PanelId(this.label);
  final String label;
}

class Panel {
  const Panel(this.id, this.points);
  final PanelId id;
  final List<Pt> points;

  double get minX => points.map((p) => p.x).reduce(math.min);
  double get maxX => points.map((p) => p.x).reduce(math.max);
  double get minY => points.map((p) => p.y).reduce(math.min);
  double get maxY => points.map((p) => p.y).reduce(math.max);
  double get width => maxX - minX;
  double get height => maxY - minY;
}

class Segment {
  const Segment(this.a, this.b, this.type);
  final Pt a, b;
  final LineType type;
}

class BoxSpec {
  BoxSpec({
    required this.width,
    required this.height,
    required this.depth,
    double? glue,
    double? tuck,
    double? dust,
  })  : glue = glue ?? math.min(15, depth),
        tuck = tuck ?? math.min(15, depth),
        dust = dust ?? math.min(depth * 0.6, width / 2);

  final double width, height, depth, glue, tuck, dust;

  /// Mensaje de error, o null si las medidas son válidas.
  String? validate() {
    if ([width, height, depth, glue, tuck, dust]
        .any((v) => !v.isFinite || v <= 0)) {
      return 'Todas las medidas deben ser mayores que 0.';
    }
    if (glue > depth) return 'El área de pegado no puede superar la profundidad.';
    if (tuck > depth) return 'La pestaña no puede superar la profundidad.';
    if (dust > width / 2) return 'La solapa no puede superar la mitad del ancho.';
    return null;
  }
}

class BoxNet {
  BoxNet._(this.panels, this.segments, this.width, this.height);
  final List<Panel> panels;
  final List<Segment> segments;
  final double width, height;

  Panel panel(PanelId id) => panels.firstWhere((p) => p.id == id);

  /// El plano se construye con las pestañas elegidas en [parts].
  factory BoxNet.from(BoxSpec s, [Map<PanelId, FacePart>? parts]) {
    final error = s.validate();
    if (error != null) throw ArgumentError(error);
    final chosen = parts ?? const <PanelId, FacePart>{}; // nunca se inventan
    final w = s.width, h = s.height, d = s.depth;

    // Caras unidas: (x, y, ancho, alto, lados sin unión).
    final faces = <PanelId, (double, double, double, double, List<Side>)>{
      PanelId.front: (0, 0, w, h, [Side.left, Side.bottom]),
      PanelId.right: (w, 0, d, h, [Side.top, Side.bottom]),
      PanelId.back: (w + d, 0, w, h, [Side.top]),
      PanelId.left: (2 * w + d, 0, d, h, [Side.top, Side.bottom, Side.right]),
      PanelId.top: (0, -d, w, d, [Side.top, Side.left, Side.right]),
      PanelId.bottom: (w + d, h, w, d, [Side.bottom, Side.left, Side.right]),
    };
    final raw = <(PanelId?, List<Pt>)>[];
    for (final MapEntry(key: id, value: (x, y, fw, fh, free))
        in faces.entries) {
      raw.add((
        id,
        [(x: x, y: y), (x: x + fw, y: y), (x: x + fw, y: y + fh), (x: x, y: y + fh)]
      ));
      final shape = FaceShape(fw, fh, chosen[id]?.flaps ?? const {});
      for (final side in free) {
        final tab = shape.tabs[side];
        if (tab == null) continue;
        raw.add((
          flapPanels[(id, side)],
          [for (final p in tab) (x: p.x + x, y: p.y + y)]
        ));
      }
    }
    final all = [for (final r in raw) ...r.$2];
    final minX = all.map((p) => p.x).reduce(math.min);
    final minY = all.map((p) => p.y).reduce(math.min);
    final shapes = [
      for (final (id, points) in raw)
        (id, [for (final p in points) (x: p.x - minX, y: p.y - minY)])
    ];
    final panels = [
      for (final (id, points) in shapes)
        if (id != null) Panel(id, points)
    ];

    // Una arista compartida por dos paneles es doblez; el resto es corte.
    String key(Pt p) => '${p.x.toStringAsFixed(4)},${p.y.toStringAsFixed(4)}';
    final edges = <String, (Pt, Pt, int)>{};
    for (final (_, points) in shapes) {
      for (var i = 0; i < points.length; i++) {
        final a = points[i];
        final b = points[(i + 1) % points.length];
        final k = ([key(a), key(b)]..sort()).join('|');
        edges[k] = (a, b, (edges[k]?.$3 ?? 0) + 1);
      }
    }
    return BoxNet._(
      panels,
      [
        for (final e in edges.values)
          Segment(e.$1, e.$2, e.$3 > 1 ? LineType.fold : LineType.cut)
      ],
      all.map((p) => p.x).reduce(math.max) - minX,
      all.map((p) => p.y).reduce(math.max) - minY,
    );
  }
}
