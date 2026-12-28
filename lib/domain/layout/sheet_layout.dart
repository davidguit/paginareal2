/// Acomodo de piezas a escala 1:1. Dart puro, en mm. Nunca escala.
library;

import 'dart:math' as math;

class Piece {
  const Piece(this.id, this.w, this.h);
  final String id;
  final double w, h;
}

/// Ventana (sx, sy, w, h) de una pieza colocada en (x, y) del área útil.
/// Si [rotated], la ventana se mide sobre la pieza ya girada 90 grados.
class Placement {
  const Placement(this.id, this.x, this.y, this.sx, this.sy, this.w, this.h,
      {this.rotated = false, this.part = ''});
  final String id, part;
  final double x, y, sx, sy, w, h;
  final bool rotated;
}

int _tiles(double size, double room, double overlap) =>
    size <= room ? 1 : 1 + ((size - room) / (room - overlap) - 1e-9).ceil();

/// [width] y [height] son el área útil de la hoja.
List<List<Placement>> layoutPieces(
  List<Piece> pieces, {
  required double width,
  required double height,
  double gap = 4,
  double overlap = 10,
}) {
  if (width <= overlap || height <= overlap) {
    throw ArgumentError('La hoja es demasiado pequeña.');
  }
  final pages = <List<Placement>>[];
  final tiled = <List<Placement>>[];
  var x = 0.0, y = 0.0, row = 0.0;
  final sorted = [...pieces]
    ..sort((a, b) => math.max(b.w, b.h).compareTo(math.max(a.w, a.h)));
  for (final p in sorted) {
    final normal = p.w <= width && p.h <= height;
    final turned = p.h <= width && p.w <= height;
    if (normal || turned) {
      final r = !normal || (turned && p.w < p.h && p.h <= width);
      final w = r ? p.h : p.w, h = r ? p.w : p.h;
      if (pages.isNotEmpty && x + w > width) {
        x = 0;
        y += row + gap;
        row = 0;
      }
      if (pages.isEmpty || y + h > height) {
        pages.add([]);
        x = y = row = 0;
      }
      pages.last.add(Placement(p.id, x, y, 0, 0, w, h, rotated: r));
      x += w + gap;
      row = math.max(row, h);
    } else {
      // No cabe: se divide en varias hojas con solape.
      int count(double w, double h) =>
          _tiles(w, width, overlap) * _tiles(h, height, overlap);
      final r = count(p.h, p.w) < count(p.w, p.h);
      final w = r ? p.h : p.w, h = r ? p.w : p.h;
      final nx = _tiles(w, width, overlap), ny = _tiles(h, height, overlap);
      for (var j = 0; j < ny; j++) {
        for (var i = 0; i < nx; i++) {
          final sx = i * (width - overlap), sy = j * (height - overlap);
          tiled.add([
            Placement(p.id, 0, 0, sx, sy, math.min(width, w - sx),
                math.min(height, h - sy),
                rotated: r, part: 'fila ${j + 1}, columna ${i + 1}')
          ]);
        }
      }
    }
  }
  return [...pages, ...tiled];
}
