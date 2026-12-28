import 'package:evrom_box_design/domain/box/separate_faces.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('las pestañas agrandan la pieza y crean dobleces', () {
    final s = FaceShape(100, 150, {Side.left: 15, Side.top: 20});
    expect([s.width, s.height], [115, 170]);
    expect(s.folds.length, 2);
    expect(s.cuts.length, 8);
  });

  test('se guardan y recuperan', () {
    const part = FacePart(included: false, flaps: {Side.right: 12});
    final back = FacePart.fromJson(part.toJson());
    expect(back.included, false);
    expect(back.flaps, {Side.right: 12});
  });
}
