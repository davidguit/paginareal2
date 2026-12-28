import 'package:evrom_box_design/core/units.dart';
import 'package:evrom_box_design/data/app_store.dart';
import 'package:evrom_box_design/data/project.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('conversión de unidades', () {
    expect(Unit.cm.toMm(11.43), closeTo(114.3, 1e-9));
    expect(Unit.cm.format(100), '10');
    expect(parseMeasure('4,5'), 4.5);
    expect(parseMeasure('-1'), isNull);
  });

  test('los proyectos persisten', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore(prefs);
    await store.add(Project(
        id: '1', name: 'A', width: 100, height: 150, depth: 80,
        updatedAt: DateTime(2026)));
    await store.duplicate(store.projects.first);
    expect(AppStore(prefs).projects.length, 2);
  });
}
