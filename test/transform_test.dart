import 'package:evrom_box_design/domain/design/design.dart';
import 'package:evrom_box_design/domain/design/transform.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const e = El(id: '1', type: 'rect', x: 50, y: 50, w: 20, h: 10);

  test('redimensiona desde una esquina con la opuesta fija', () {
    final s = resizedSize(e, 1, 1, (x: 80, y: 60), true);
    expect(s.w, closeTo(40, 1e-9));
    expect(s.h, closeTo(20, 1e-9));
    final c = centerFrom(anchorOf(e, 1, 1), 1, 1, s.w, s.h, 0);
    expect(c.x, closeTo(60, 1e-9));
    expect(c.y, closeTo(55, 1e-9));
  });

  test('un lateral solo cambia el ancho', () {
    final s = resizedSize(e, 1, 0, (x: 70, y: 99), true);
    expect(s.w, closeTo(30, 1e-9));
    expect(s.h, 10);
  });

  test('ajuste magnético al centro de la cara', () {
    final r = snapMove(
        moving: e, to: (x: 49, y: 70), others: const [],
        width: 100, height: 200, threshold: 2);
    expect(r.x, 50);
    expect(r.gx, 50);
    expect(r.gy, isNull);
  });

  test('recortar conserva la escala y se puede revertir', () {
    final c = cropped(e, l: 0.25);
    expect(c.w, closeTo(15, 1e-9));
    expect(cropped(c, l: 0).w, closeTo(20, 1e-9));
  });
}
