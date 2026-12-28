import 'package:evrom_box_design/domain/design/arrange.dart';
import 'package:evrom_box_design/domain/design/design.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  El box(String id, [String group = '']) =>
      El(id: id, type: 'rect', x: 0, y: 0, w: 1, h: 1, group: group);
  final items = [box('a', 'g'), box('b', 'g'), box('c')];

  test('las copias forman un grupo nuevo', () {
    var n = 0;
    final c = cloneItems(items, () => '${n++}');
    expect(c[0].group, c[1].group);
    expect(c[0].group, isNot('g'));
    expect(c[2].group, '');
  });

  test('ordena capas', () {
    List<String> ids(Order o) =>
        [for (final e in reorder(items, {'a'}, o)) e.id];
    expect(ids(Order.front), ['b', 'c', 'a']);
    expect(ids(Order.forward), ['b', 'a', 'c']);
  });
}
