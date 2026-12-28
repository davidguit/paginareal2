import 'package:evrom_box_design/domain/box/box_geometry.dart';
import 'package:evrom_box_design/domain/box/separate_faces.dart';
import 'package:evrom_box_design/domain/layout/sheet_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el plano cambia al quitar o agrandar pestañas', () {
    final spec = BoxSpec(width: 100, height: 150, depth: 80);
    final none = BoxNet.from(spec, {});
    expect([none.width, none.height], [360, 310]);
    final one = BoxNet.from(spec, {
      PanelId.back: const FacePart(flaps: {Side.top: 100})
    });
    expect(one.height, 330);
    expect(one.segments.where((s) => s.type == LineType.fold).length, 6);
  });

  test('las hojas se guardan y recuperan', () {
    final s = Sheet(pieces: [PlacedPiece('front', 10, 20, rot: 90)]);
    final back = s.copy();
    expect(back.pieces.single.rot, 90);
    expect(back.pieces.single.extent(100, 50).$1, closeTo(50, 1e-9));
  });
}
