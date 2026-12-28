import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../features/editor/text_layout.dart';

/// Fuentes TTF/OTF importadas; viven en la carpeta privada de la app.
class FontStore {
  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    return Directory('${base.path}/fonts').create(recursive: true);
  }

  static Future<void> _register(File file) async {
    final file0 = file.uri.pathSegments.last;
    final name = file0.substring(0, file0.lastIndexOf('.'));
    final bytes = await file.readAsBytes();
    await (FontLoader(name)
          ..addFont(Future.value(ByteData.sublistView(bytes))))
        .load();
    fonts[name] = name;
  }

  static Future<void> loadAll() async {
    try {
      for (final f in (await _dir()).listSync().whereType<File>()) {
        await _register(f);
      }
    } catch (_) {
      // Una fuente dañada no debe impedir abrir la app.
    }
  }

  static Future<void> add(String fileName, Uint8List bytes) async {
    final file = File('${(await _dir()).path}/$fileName');
    await file.writeAsBytes(bytes);
    await _register(file);
  }
}
