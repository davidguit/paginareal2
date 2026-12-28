import 'package:evrom_box_design/domain/layout/sheet_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('una pieza grande se gira sin escalarse', () {
    final p = layoutPieces([const Piece('a', 375, 280)],
        width: 281, height: 394).single.single;
    expect([p.rotated, p.w, p.h], [true, 280, 375]);
  });

  test('si no cabe se divide y cubre toda la pieza', () {
    final pages = layoutPieces([const Piece('a', 375, 340)],
        width: 194, height: 260);
    expect(pages.length, 4);
    final last = pages.last.single;
    expect(last.sx + last.w, anyOf(375, 340));
    expect(last.sy + last.h, anyOf(375, 340));
  });
}
