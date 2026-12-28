import 'package:evrom_box_design/domain/box/box_geometry.dart';
import 'package:evrom_box_design/domain/box/box_model.dart';
import 'package:evrom_box_design/domain/box/separate_faces.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final model = buildModel(100, 150, 40, {
    for (final id in mainFaces)
      id: FacePart(flaps: {for (final s in Side.values) s: 10})
  });

  test('cada pieza queda unida a su bisagra en todo el armado', () {
    for (final part in model.where((p) => p.hinge != null)) {
      for (final t in [0.0, 0.3, 0.7, 1.0]) {
        for (final v in [part.hinge!.$1, part.hinge!.$2]) {
          final a = part.fold(v, t), b = part.parent!.fold(v, t);
          expect(a.x, closeTo(b.x, 1e-9));
          expect(a.y, closeTo(b.y, 1e-9));
          expect(a.z, closeTo(b.z, 1e-9));
        }
      }
    }
  });

  test('la caja armada cierra', () {
    final left = model.firstWhere((p) => p.id == 'left');
    final end = left.fold((x: 280, y: 0), 1);
    expect(end.x, closeTo(0, 1e-9));
    expect(end.z, closeTo(0, 1e-9));
  });

  test('solo existen las pestañas elegidas', () {
    expect(buildModel(100, 150, 40, {}).length, 6);
    final one = buildModel(100, 150, 40, {
      PanelId.back: const FacePart(flaps: {Side.top: 10})
    });
    expect(one.where((p) => p.isFlap).single.id, 'back_top');
  });
}
