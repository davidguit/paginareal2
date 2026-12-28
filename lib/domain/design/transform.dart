/// Cálculos de manipulación directa. Dart puro, en mm.
library;

import 'dart:math' as math;
import '../box/box_geometry.dart';
import 'design.dart';

Pt rotatePt(Pt v, double a) => (
      x: v.x * math.cos(a) - v.y * math.sin(a),
      y: v.x * math.sin(a) + v.y * math.cos(a),
    );

/// Controles visibles: (-1, 0, 1) en cada eje, sin deformaciones inesperadas.
List<(int, int)> handlesFor(El e, bool keepRatio) {
  const corners = [(-1, -1), (1, -1), (-1, 1), (1, 1)];
  const sides = [(-1, 0), (1, 0)];
  const vertical = [(0, -1), (0, 1)];
  return switch (e.type) {
    'line' => sides,
    'text' => [...corners, ...sides],
    'image' when keepRatio => corners,
    _ => [...corners, ...sides, ...vertical],
  };
}

/// Punto opuesto al control arrastrado; permanece fijo al redimensionar.
Pt anchorOf(El e, int hx, int hy) {
  final v = rotatePt((x: -hx * e.w / 2, y: -hy * e.h / 2), e.rot);
  return (x: e.x + v.x, y: e.y + v.y);
}

({double w, double h}) resizedSize(
    El e, int hx, int hy, Pt pointer, bool keepRatio) {
  final a = anchorOf(e, hx, hy);
  final v = rotatePt((x: pointer.x - a.x, y: pointer.y - a.y), -e.rot);
  var w = hx == 0 ? e.w : math.max(2.0, v.x * hx);
  var h = hy == 0 ? e.h : math.max(0.5, v.y * hy);
  if (keepRatio && hx != 0 && hy != 0) {
    final s = math.max(w / e.w, h / e.h);
    w = e.w * s;
    h = e.h * s;
  }
  return (w: w, h: h);
}

Pt centerFrom(Pt anchor, int hx, int hy, double w, double h, double rot) {
  final v = rotatePt((x: hx * w / 2, y: hy * h / 2), rot);
  return (x: anchor.x + v.x, y: anchor.y + v.y);
}

/// Ajuste magnético de bordes y centros contra la cara, objetos y cuadrícula.
({double x, double y, double? gx, double? gy}) snapMove({
  required El moving,
  required Pt to,
  required Iterable<El> others,
  required double width,
  required double height,
  required double threshold,
  bool grid = false,
}) {
  (double, double) half(El e) {
    final c = math.cos(e.rot).abs(), s = math.sin(e.rot).abs();
    return ((e.w * c + e.h * s) / 2, (e.w * s + e.h * c) / 2);
  }

  (double, double?) axis(double pos, double size, double max,
      Iterable<(double, double)> boxes) {
    final targets = [
      0.0,
      max / 2,
      max,
      for (final (c, h) in boxes) ...[c - h, c, c + h],
      if (grid)
        for (var g = 10.0; g < max; g += 10) g,
    ];
    var best = threshold;
    var result = pos;
    double? guide;
    for (final t in targets) {
      for (final offset in [-size, 0.0, size]) {
        final d = t - (pos + offset);
        if (d.abs() < best) {
          best = d.abs();
          result = pos + d;
          guide = t;
        }
      }
    }
    return (result, guide);
  }

  final (hw, hh) = half(moving);
  final (x, gx) =
      axis(to.x, hw, width, [for (final o in others) (o.x, half(o).$1)]);
  final (y, gy) =
      axis(to.y, hh, height, [for (final o in others) (o.y, half(o).$2)]);
  return (x: x, y: y, gx: gx, gy: gy);
}

/// Recorte no destructivo: el cuadro se encoge sin cambiar la escala.
El cropped(El e, {double? l, double? t, double? r, double? b}) {
  final nl = l ?? e.cropL, nt = t ?? e.cropT;
  final nr = r ?? e.cropR, nb = b ?? e.cropB;
  return e.copy({
    'cropL': nl, 'cropT': nt, 'cropR': nr, 'cropB': nb,
    'w': e.w * (1 - nl - nr) / (1 - e.cropL - e.cropR),
    'h': e.h * (1 - nt - nb) / (1 - e.cropT - e.cropB),
  });
}
