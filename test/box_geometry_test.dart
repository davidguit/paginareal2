import 'package:evrom_box_design/domain/box/box_geometry.dart';
import 'package:evrom_box_design/domain/box/separate_faces.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final net = BoxNet.from(BoxSpec(width: 100, height: 150, depth: 80), {
    PanelId.front: const FacePart(flaps: {Side.left: 15}),
    PanelId.right: const FacePart(flaps: {Side.top: 48, Side.bottom: 48}),
    PanelId.left: const FacePart(flaps: {Side.top: 48, Side.bottom: 48}),
    PanelId.top: const FacePart(flaps: {Side.top: 15}),
    PanelId.bottom: const FacePart(flaps: {Side.bottom: 15}),
  });

  test('tamaño y caras reales', () {
    expect(net.width, 375); // 15 + 2*100 + 2*80
    expect(net.height, 340); // 150 + 2*(80+15)
    expect(net.panel(PanelId.front).width, 100);
    expect(net.panel(PanelId.right).width, 80);
    expect(net.panel(PanelId.top).height, 80);
  });

  test('12 dobleces y todo dentro del plano', () {
    expect(net.segments.where((s) => s.type == LineType.fold).length, 12);
    for (final p in net.panels) {
      expect(p.minX >= 0 && p.minY >= 0, isTrue);
      expect(p.maxX <= net.width && p.maxY <= net.height, isTrue);
    }
  });

  test('rechaza medidas inválidas', () {
    expect(() => BoxNet.from(BoxSpec(width: 0, height: 1, depth: 1)),
        throwsArgumentError);
  });
}
