import 'package:evrom_box_design/domain/design/design.dart';
import 'package:evrom_box_design/domain/design/selection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  El box(String id, double x) =>
      El(id: id, type: 'rect', x: x, y: 10, w: 10, h: 10);
  final items = [box('a', 5), box('b', 20), box('c', 65)];

  test('alinea a la izquierda', () {
    expect(alignItems(items, AlignTo.left).map((e) => e.x), [5, 5, 5]);
  });

  test('distribuye con el mismo espacio', () {
    final r = distributeItems(items, horizontal: true);
    expect(r.map((e) => e.x), [5, 35, 65]);
  });

  test('escala un grupo desde un punto fijo', () {
    final r = scaleItems(items, (x: 0, y: 5), 2);
    expect(r.last.x, 130);
    expect(r.last.w, 20);
  });

  test('gira un conjunto alrededor de un punto', () {
    final r = rotateItems(items, (x: 0, y: 10), 3.141592653589793);
    expect(r.last.x, closeTo(-65, 1e-9));
  });
}
