/// Operaciones sobre varios elementos. Dart puro, en mm.
library;

import 'dart:math' as math;
import '../box/box_geometry.dart';
import 'design.dart';

typedef Bounds = ({double l, double t, double r, double b});

enum AlignTo { left, centerX, right, top, centerY, bottom }

Bounds boundsOf(Iterable<El> items) {
  var l = double.infinity, t = double.infinity;
  var r = -double.infinity, b = -double.infinity;
  for (final e in items) {
    final c = math.cos(e.rot).abs(), s = math.sin(e.rot).abs();
    final hw = (e.w * c + e.h * s) / 2, hh = (e.w * s + e.h * c) / 2;
    l = math.min(l, e.x - hw);
    t = math.min(t, e.y - hh);
    r = math.max(r, e.x + hw);
    b = math.max(b, e.y + hh);
  }
  return (l: l, t: t, r: r, b: b);
}

/// Un grupo cuenta como una sola unidad al alinear o distribuir.
List<List<El>> _units(List<El> items) {
  final map = <String, List<El>>{};
  for (final e in items) {
    map.putIfAbsent(e.group.isEmpty ? e.id : e.group, () => []).add(e);
  }
  return map.values.toList();
}

List<El> _shift(List<El> unit, double dx, double dy) =>
    [for (final e in unit) e.copy({'x': e.x + dx, 'y': e.y + dy})];

List<El> alignItems(List<El> items, AlignTo to) {
  final all = boundsOf(items);
  return [
    for (final u in _units(items))
      ...() {
        final b = boundsOf(u);
        return switch (to) {
          AlignTo.left => _shift(u, all.l - b.l, 0),
          AlignTo.right => _shift(u, all.r - b.r, 0),
          AlignTo.centerX => _shift(u, (all.l + all.r - b.l - b.r) / 2, 0),
          AlignTo.top => _shift(u, 0, all.t - b.t),
          AlignTo.bottom => _shift(u, 0, all.b - b.b),
          AlignTo.centerY => _shift(u, 0, (all.t + all.b - b.t - b.b) / 2),
        };
      }()
  ];
}

/// Deja el mismo espacio entre unidades; los extremos no se mueven.
List<El> distributeItems(List<El> items, {required bool horizontal}) {
  double start(Bounds b) => horizontal ? b.l : b.t;
  double end(Bounds b) => horizontal ? b.r : b.b;
  final units = _units(items)
    ..sort((a, b) {
      final x = boundsOf(a), y = boundsOf(b);
      return (start(x) + end(x)).compareTo(start(y) + end(y));
    });
  if (units.length < 3) return items;
  final boxes = [for (final u in units) boundsOf(u)];
  final used = boxes.fold(0.0, (sum, b) => sum + end(b) - start(b));
  final gap = (end(boxes.last) - start(boxes.first) - used) / (units.length - 1);
  var cursor = start(boxes.first);
  final result = <El>[];
  for (var i = 0; i < units.length; i++) {
    final d = cursor - start(boxes[i]);
    result.addAll(_shift(units[i], horizontal ? d : 0, horizontal ? 0 : d));
    cursor += end(boxes[i]) - start(boxes[i]) + gap;
  }
  return result;
}

/// Escala proporcional alrededor de [anchor].
List<El> scaleItems(List<El> items, Pt anchor, double s) => [
      for (final e in items)
        e.copy({
          'x': anchor.x + (e.x - anchor.x) * s,
          'y': anchor.y + (e.y - anchor.y) * s,
          'w': e.w * s,
          'h': e.h * s,
          'fontSize': e.fontSize * s,
          'letterSpacing': e.letterSpacing * s,
          'stroke': e.stroke * s,
        })
    ];

/// Gira el conjunto alrededor de [c] sin perder posiciones relativas.
List<El> rotateItems(List<El> items, Pt c, double angle) {
  final cos = math.cos(angle), sin = math.sin(angle);
  return [
    for (final e in items)
      e.copy({
        'x': c.x + (e.x - c.x) * cos - (e.y - c.y) * sin,
        'y': c.y + (e.x - c.x) * sin + (e.y - c.y) * cos,
        'rot': e.rot + angle,
      })
  ];
}
