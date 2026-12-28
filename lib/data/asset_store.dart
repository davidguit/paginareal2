import 'dart:io';
import 'dart:ui' as ui;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../domain/design/design.dart';

/// Copia las imágenes a la carpeta privada de la app.
class AssetStore {
  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    return Directory('${base.path}/assets').create(recursive: true);
  }

  Future<String?> pick() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    final ext = file.name.split('.').last.toLowerCase();
    final name = '${DateTime.now().microsecondsSinceEpoch}.$ext';
    await file.saveTo('${(await _dir()).path}/$name');
    return name;
  }

  Future<String> saveBytes(List<int> bytes, String ext) async {
    final name = '${DateTime.now().microsecondsSinceEpoch}.$ext';
    await File('${(await _dir()).path}/$name').writeAsBytes(bytes);
    return name;
  }

  /// Todas las imágenes usadas; omite las que no se puedan leer.
  Future<Map<String, ui.Image>> loadAll(Design design) async {
    final result = <String, ui.Image>{};
    for (final list in design.values) {
      for (final e in list) {
        final name = e.asset;
        if (name == null || result.containsKey(name)) continue;
        final image = await load(name);
        if (image != null) result[name] = image;
      }
    }
    return result;
  }

  /// Vista previa de hasta 2048 px de ancho; el original se conserva.
  Future<ui.Image?> load(String name) async {
    try {
      final bytes = await File('${(await _dir()).path}/$name').readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes,
          targetWidth: 2048, allowUpscaling: false);
      return (await codec.getNextFrame()).image;
    } catch (_) {
      return null;
    }
  }
}
