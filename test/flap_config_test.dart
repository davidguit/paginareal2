import 'package:evrom_box_design/domain/box/box_geometry.dart';
import 'package:evrom_box_design/domain/box/box_model.dart';
import 'package:evrom_box_design/domain/box/separate_faces.dart';
import 'package:flutter_test/flutter_test.dart';

/// El 3D debe tener exactamente las pestañas elegidas, unidas y a su medida.
void check(Map<PanelId, FacePart> chosen) {
  final model = buildModel(100, 150, 80, chosen);
  final wanted = [
    for (final e in chosen.entries)
      for (final f in e.value.flaps.entries) '${e.key.name}_${f.key.name}'
  ]..sort();
  final flaps = model.where((p) => p.isFlap).toList();
  expect((flaps.map((p) => p.id).toList()..sort()).join(), wanted.join());
  expect(model.length, 6 + wanted.length);
  for (final flap in flaps) {
    final side = Side.values.byName(flap.id.split('_').last);
    final (a, b) = flap.hinge!;
    final tip = flap.points[1];
    final size = side.index.isEven ? (tip.y - a.y).abs() : (tip.x - a.x).abs();
    expect(size, closeTo(chosen[flap.face]!.flaps[side]!, 1e-9));
    for (final t in [0.0, 0.55, 1.0]) {
      for (final v in [a, b]) {
        final p = flap.fold(v, t), q = flap.parent!.fold(v, t);
        expect((p.x - q.x).abs() + (p.y - q.y).abs() + (p.z - q.z).abs(),
            closeTo(0, 1e-9));
      }
    }
  }
}

void main() {
  test('1. sin pestañas', () {
    check({});
    final net = BoxNet.from(BoxSpec(width: 100, height: 150, depth: 80));
    expect(net.panels.length, 6);
  });

  test('2. pestañas en dos caras', () {
    check({
      PanelId.front: const FacePart(flaps: {Side.left: 15}),
      PanelId.top: const FacePart(flaps: {Side.top: 20}),
    });
  });

  test('3. pestañas en todas las caras y lados', () {
    check({
      for (final id in mainFaces)
        id: FacePart(flaps: {for (final s in Side.values) s: 12})
    });
  });

  test('4. pestañas de medidas distintas', () {
    check({
      PanelId.front: const FacePart(flaps: {Side.left: 8, Side.bottom: 25}),
      PanelId.right: const FacePart(flaps: {Side.top: 40}),
      PanelId.bottom: const FacePart(flaps: {Side.right: 5}),
    });
  });
}
