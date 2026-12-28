/// Hojas y piezas acomodadas a mano. Dart puro, en mm.
library;

import 'dart:math' as math;

const papers = {
  'Carta': (215.9, 279.4),
  'A4': (210.0, 297.0),
  'A3': (297.0, 420.0),
  'Tabloide': (279.4, 431.8),
};

class PlacedPiece {
  PlacedPiece(this.id, this.x, this.y, {this.rot = 0, this.scale = 1});
  final String id; // 'net' o el nombre de la cara
  double x, y, rot, scale; // centro en mm, grados, 1 = tamaño real

  /// Ancho y alto ocupados por una pieza de [w] x [h] ya girada y escalada.
  (double, double) extent(double w, double h) {
    final a = rot * math.pi / 180;
    final c = math.cos(a).abs(), s = math.sin(a).abs();
    return ((w * c + h * s) * scale, (w * s + h * c) * scale);
  }

  Map<String, dynamic> toJson() =>
      {'id': id, 'x': x, 'y': y, 'rot': rot, 'scale': scale};
  factory PlacedPiece.fromJson(Map<String, dynamic> j) => PlacedPiece(
      j['id'] as String,
      (j['x'] as num).toDouble(),
      (j['y'] as num).toDouble(),
      rot: (j['rot'] as num).toDouble(),
      scale: (j['scale'] as num).toDouble());
}

class Sheet {
  Sheet(
      {this.shortSide = 210,
      this.longSide = 297,
      this.landscape = false,
      List<PlacedPiece>? pieces})
      : pieces = pieces ?? [];
  double shortSide, longSide;
  bool landscape;
  final List<PlacedPiece> pieces;

  double get width => landscape ? longSide : shortSide;
  double get height => landscape ? shortSide : longSide;

  Sheet copy() => Sheet.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        's': shortSide,
        'l': longSide,
        'land': landscape,
        'pieces': [for (final p in pieces) p.toJson()],
      };
  factory Sheet.fromJson(Map<String, dynamic> j) => Sheet(
        shortSide: (j['s'] as num).toDouble(),
        longSide: (j['l'] as num).toDouble(),
        landscape: j['land'] as bool,
        pieces: [
          for (final p in j['pieces'] as List)
            PlacedPiece.fromJson(p as Map<String, dynamic>)
        ],
      );
}
