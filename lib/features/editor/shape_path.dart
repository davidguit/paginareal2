import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Contorno de cada figura dentro de [r]. Sirve para dibujar y para marcos.
Path shapePath(String type, Rect r) {
  Path poly(List<(double, double)> points) => Path()
    ..addPolygon([
      for (final (x, y) in points)
        Offset(r.left + x * r.width, r.top + y * r.height)
    ], true);
  List<(double, double)> ring(int n, [double inner = 1]) => [
        for (var i = 0; i < n; i++)
          (
            0.5 + math.sin(i * 2 * math.pi / n) * (i.isEven ? 0.5 : inner / 2),
            0.5 - math.cos(i * 2 * math.pi / n) * (i.isEven ? 0.5 : inner / 2)
          )
      ];
  Offset at(double x, double y) =>
      Offset(r.left + x * r.width, r.top + y * r.height);
  switch (type) {
    case 'ellipse':
      return Path()..addOval(r);
    case 'roundRect':
      return Path()
        ..addRRect(RRect.fromRectAndRadius(
            r, Radius.circular(r.shortestSide * 0.2)));
    case 'triangle':
      return poly([(0.5, 0), (1, 1), (0, 1)]);
    case 'diamond':
      return poly([(0.5, 0), (1, 0.5), (0.5, 1), (0, 0.5)]);
    case 'pentagon':
      return poly(ring(5));
    case 'hexagon':
      return poly(ring(6));
    case 'star':
      return poly(ring(10, 0.45));
    case 'arrow':
      return poly([
        (0, 0.3), (0.6, 0.3), (0.6, 0), (1, 0.5), //
        (0.6, 1), (0.6, 0.7), (0, 0.7)
      ]);
    case 'heart':
      Path curve(Path p, List<Offset> c) => p
        ..cubicTo(c[0].dx, c[0].dy, c[1].dx, c[1].dy, c[2].dx, c[2].dy);
      final p = Path()..moveTo(at(0.5, 1).dx, at(0.5, 1).dy);
      curve(p, [at(-0.25, 0.55), at(0.05, -0.2), at(0.5, 0.25)]);
      curve(p, [at(0.95, -0.2), at(1.25, 0.55), at(0.5, 1)]);
      return p..close();
    default:
      return Path()..addRect(r);
  }
}
