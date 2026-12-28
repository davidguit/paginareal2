import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// IS-Net general (DIS) en el propio equipo, apto para celulares. La foto no sale del dispositivo.
const _url = 'https://github.com/danielgatis/rembg/releases/download/v0.0.0/'
    'isnet-general-use.onnx';
const _sha = '60920e99c45464f2ba57bee2ad08c919a52bbf852739e96947fbb4358c0d964a';
const _side = 1024;

Future<File> _model(void Function(double) progress) async {
  final dir = await getApplicationSupportDirectory();
  final file = File('${dir.path}/isnet_general.onnx');
  if (await file.exists()) return file;
  final part = File('${file.path}.part');
  final client = http.Client();
  try {
    final response = await client.send(http.Request('GET', Uri.parse(_url)));
    if (response.statusCode != 200) {
      throw HttpException('Descarga: ${response.statusCode}');
    }
    final sink = part.openWrite();
    var got = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        got += chunk.length;
        progress(got / 178648008);
      }
    } finally {
      await sink.close();
    }
  } finally {
    client.close();
  }
  if ((await sha256.bind(part.openRead()).first).toString() != _sha) {
    await part.delete();
    throw const FileSystemException('El modelo llegó dañado; reintenta.');
  }
  return part.rename(file.path);
}

/// Devuelve la máscara alfa de 1024 × 1024 como imagen.
Future<ui.Image> birefnetMask(
    ui.Image photo, void Function(double) progress) async {
  final path = (await _model(progress)).path;
  progress(1);

  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
      photo,
      ui.Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
      const ui.Rect.fromLTWH(0, 0, 1024, 1024),
      ui.Paint()..filterQuality = ui.FilterQuality.medium);
  final picture = recorder.endRecording();
  final small = await picture.toImage(_side, _side);
  final rgba = (await small.toByteData())!.buffer.asUint8List();
  small.dispose();
  picture.dispose();

  const n = _side * _side;
  final input = Float32List(3 * n);
  for (var i = 0; i < n; i++) {
    for (var c = 0; c < 3; c++) {
      input[c * n + i] = rgba[i * 4 + c] / 255 - 0.5;
    }
  }

  final session = await OnnxRuntime().createSession(path);
  final List<dynamic> logits;
  try {
    final value = await OrtValue.fromList(input, [1, 3, _side, _side]);
    final out = await session.run({session.inputNames.first: value});
    logits = await out[session.outputNames.first]!.asFlattenedList();
    await value.dispose();
    for (final o in out.values) {
      await o.dispose();
    }
  } finally {
    await session.close();
  }

  final mask = Uint8List(4 * n);
  for (var i = 0; i < n; i++) {
    final a = (255 * (logits[i] as num).clamp(0, 1)).round();
    mask.fillRange(i * 4, i * 4 + 4, a);
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(mask);
  final descriptor = ui.ImageDescriptor.raw(buffer,
      width: _side, height: _side, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await descriptor.instantiateCodec();
  final frame = await codec.getNextFrame();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  return frame.image;
}
