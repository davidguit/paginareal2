import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/units.dart';
import '../domain/box/box_geometry.dart';
import '../domain/box/separate_faces.dart';
import '../domain/design/design.dart';
import '../domain/layout/sheet_plan.dart';
import 'project.dart';

/// Estado y persistencia local. En la Fase 7 se sincroniza con Supabase.
class AppStore extends ChangeNotifier {
  AppStore(this._prefs) {
    final raw = _prefs.getString('projects');
    if (raw != null) {
      _items = (jsonDecode(raw) as List)
          .map((e) => Project.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    unit = _prefs.getString('unit') == 'mm' ? Unit.mm : Unit.cm;
  }

  final SharedPreferences _prefs;
  List<Project> _items = [];
  Unit unit = Unit.cm;
  int _seq = 0;

  List<Project> get projects => _sorted(false);
  List<Project> get templates => _sorted(true);
  List<Project> _sorted(bool tpl) =>
      _items.where((p) => p.isTemplate == tpl).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  String newId() => '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  Future<void> add(Project p) => _commit([..._items, p]);
  Future<void> update(Project p) => _commit([
  for (final x in _items)
    if (x.id == p.id) p else x]);
  Future<void> rename(Project p, String name) => _commit(
      [for (final x in _items) x.id == p.id ? x.copyWith(name: name) : x]);
  Future<void> duplicate(Project p) async {
    final copy = p.copyWith(id: newId(), name: '${p.name} (copia)');
    await copyDesign(p.id, copy.id);
    await add(copy);
  }

  Future<void> saveAsTemplate(Project p) async {
    final copy = p.copyWith(id: newId(), isTemplate: true);
    await copyDesign(p.id, copy.id);
    await add(copy);
  }

  Future<void> remove(Project p) async {
    await _prefs.remove('design_${p.id}');
    await _prefs.remove('parts_${p.id}');
    await _prefs.remove('sheets_${p.id}');
    await _commit(_items.where((x) => x.id != p.id).toList());
  }

  Design loadDesign(String id) {
    final raw = _prefs.getString('design_$id');
    if (raw == null) return {};
    return designFromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveDesign(String id, Design d) =>
      _prefs.setString('design_$id', jsonEncode(designToJson(d)));

  Future<void> copyDesign(String from, String to) async {
    final raw = _prefs.getString('design_$from');
    if (raw != null) await _prefs.setString('design_$to', raw);
    final parts = _prefs.getString('parts_$from');
    if (parts != null) await _prefs.setString('parts_$to', parts);
    final sheets = _prefs.getString('sheets_$from');
    if (sheets != null) await _prefs.setString('sheets_$to', sheets);
  }

  /// Qué caras se imprimen y sus pestañas.
  Map<PanelId, FacePart> loadParts(Project p) {
    final raw = _prefs.getString('parts_${p.id}');
    // Sin elección guardada no hay ninguna pestaña.
    if (raw == null) {
      return {for (final face in mainFaces) face: const FacePart()};
    }
    final saved = jsonDecode(raw) as Map<String, dynamic>;
    return {
      for (final face in mainFaces)
        face: saved[face.name] == null
            ? const FacePart()
            : FacePart.fromJson(saved[face.name] as Map<String, dynamic>)
    };
  }

  Future<void> saveParts(String id, Map<PanelId, FacePart> parts) =>
      _prefs.setString(
          'parts_$id',
          jsonEncode(
              {for (final e in parts.entries) e.key.name: e.value.toJson()}));

  /// Acomodo del visor: (plantilla completa, hojas).
  (Sheet, List<Sheet>)? loadSheets(String id) {
    final raw = _prefs.getString('sheets_$id');
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return (
      Sheet.fromJson(j['full'] as Map<String, dynamic>),
      [
        for (final s in j['sheets'] as List)
          Sheet.fromJson(s as Map<String, dynamic>)
      ]
    );
  }

  Future<void> saveSheets(String id, Sheet full, List<Sheet> sheets) =>
      _prefs.setString(
          'sheets_$id',
          jsonEncode({
            'full': full.toJson(),
            'sheets': [for (final s in sheets) s.toJson()],
          }));

  Future<void> setUnit(Unit u) async {
    unit = u;
    notifyListeners();
    await _prefs.setString('unit', u.name);
  }

  Future<void> _commit(List<Project> next) async {
    _items = next;
    notifyListeners();
    await _prefs.setString(
        'projects', jsonEncode([for (final p in _items) p.toJson()]));
  }
}
