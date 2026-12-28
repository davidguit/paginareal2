import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:printing/printing.dart';
import '../../core/units.dart';
import '../../data/asset_store.dart';
import '../../data/font_store.dart';

class Imported {
  const Imported(this.asset, this.widthMm);
  final String asset;
  final double widthMm;
}

Future<Uint8List> _png(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// SVG como imagen de 2048 px en su lado mayor.
Future<Uint8List> _svg(Uint8List bytes) async {
  final info = await vg.loadPicture(SvgBytesLoader(bytes), null);
  final size = info.size;
  final k = 2048 / size.longestSide;
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..scale(k)
    ..drawPicture(info.picture);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
      (size.width * k).round(), (size.height * k).round());
  picture.dispose();
  info.picture.dispose();
  return _png(image);
}

/// Elige un archivo, muestra su vista previa y lo prepara para el lienzo.
/// Devuelve null si se cancela o si era una fuente.
Future<Imported?> importFile(BuildContext context, double faceWidth) async {
  final file = await openFile();
  if (file == null || !context.mounted) return null;
  final ext = file.name.split('.').last.toLowerCase();
  final bytes = await file.readAsBytes();
  if (ext == 'ttf' || ext == 'otf') {
    await FontStore.add(file.name, bytes);
    if (context.mounted) _say(context, 'Fuente agregada a la lista de Texto.');
    return null;
  }
  final pages = <Uint8List>[];
  if (ext == 'pdf') {
    await for (final page in Printing.raster(bytes, dpi: 200)) {
      pages.add(await page.toPng());
      if (pages.length == 20) break;
    }
  } else if (ext == 'svg') {
    pages.add(await _svg(bytes));
  } else if (const ['png', 'jpg', 'jpeg', 'webp'].contains(ext)) {
    pages.add(bytes);
  }
  if (!context.mounted) return null;
  if (pages.isEmpty) {
    _say(context, 'Formato no compatible: .$ext');
    return null;
  }
  final sizes = <Size>[];
  for (final p in pages) {
    final image = await decodeImageFromList(p);
    sizes.add(Size(image.width.toDouble(), image.height.toDouble()));
    image.dispose();
  }
  if (!context.mounted) return null;
  var page = 0;
  var width = Unit.mm.format(faceWidth * 0.8);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, refresh) => AlertDialog(
        title: Text(file.name),
        scrollable: true,
        content: SizedBox(
          width: 320,
          child: Column(children: [
            Image.memory(pages[page], height: 220, fit: BoxFit.contain),
            Text('${ext.toUpperCase()} · '
                '${(bytes.length / 1024).round()} KB · '
                '${sizes[page].width.round()} × ${sizes[page].height.round()} px'),
            if (pages.length > 1)
              Wrap(spacing: 4, children: [
                for (var i = 0; i < pages.length; i++)
                  ChoiceChip(
                      label: Text('Pág. ${i + 1}'),
                      selected: page == i,
                      onSelected: (_) => refresh(() => page = i)),
              ]),
            TextFormField(
              initialValue: width,
              decoration:
                  const InputDecoration(labelText: 'Ancho en la cara (mm)'),
              onChanged: (v) => width = v,
            ),
            if (ext == 'pdf' || ext == 'svg')
              const Text('Se importa como imagen: no se edita por partes.'),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Importar')),
        ],
      ),
    ),
  );
  final mm = parseMeasure(width);
  if (ok != true || mm == null) return null;
  final asset = await AssetStore()
      .saveBytes(pages[page], ext == 'pdf' || ext == 'svg' ? 'png' : ext);
  return Imported(asset, mm);
}

void _say(BuildContext context, String text) => ScaffoldMessenger.of(context)
    .showSnackBar(SnackBar(content: Text(text)));
