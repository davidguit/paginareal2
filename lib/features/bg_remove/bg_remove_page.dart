import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'birefnet.dart';

typedef _Stroke = ({List<Offset> points, double size, double soft, bool erase});

/// Máscara = resultado de la IA + pinceladas. El original nunca se modifica.
void _paintCutout(
    Canvas canvas, ui.Image original, ui.Image mask, List<_Stroke> strokes) {
  final area = Offset.zero &
      Size(original.width.toDouble(), original.height.toDouble());
  canvas.saveLayer(area, Paint());
  canvas.drawImageRect(
      mask,
      Offset.zero & Size(mask.width.toDouble(), mask.height.toDouble()),
      area,
      Paint()..filterQuality = FilterQuality.high);
  for (final s in strokes) {
    final paint = Paint()
      ..color = Colors.white
      ..blendMode = s.erase ? BlendMode.clear : BlendMode.srcOver
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = s.size;
    if (s.soft > 0) {
      paint.maskFilter = MaskFilter.blur(BlurStyle.normal, s.size * s.soft / 4);
    }
    final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
    for (final p in s.points) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, paint);
  }
  canvas.drawImage(original, Offset.zero,
      Paint()..blendMode = BlendMode.srcIn);
  canvas.restore();
}

class BgRemovePage extends StatefulWidget {
  const BgRemovePage({super.key, this.canInsert = false});

  /// Desde el diseñador: al terminar devuelve los bytes del PNG.
  final bool canInsert;
  @override
  State<BgRemovePage> createState() => _BgRemoveState();
}

class _BgRemoveState extends State<BgRemovePage> {
  Uint8List? _bytes;
  ui.Image? _original, _mask;
  final _strokes = <_Stroke>[], _redo = <_Stroke>[];
  int _tool = 0; // 0 mover, 1 borrar, 2 restaurar
  double _size = 40, _soft = 0.3;
  bool _busy = false, _compare = false;

  @override
  void dispose() {
    _original?.dispose();
    _mask?.dispose();
    super.dispose();
  }

  Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _pick() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return;
    try {
      final bytes = await file.readAsBytes();
      final image = await _decode(bytes);
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _original = image;
        _mask = null;
        _strokes.clear();
        _redo.clear();
      });
    } catch (_) {
      _message('No se pudo leer la imagen.');
    }
  }

  double _download = 0;
  bool _cancel = false;

  Future<void> _remove() async {
    setState(() {
      _busy = true;
      _download = 0;
      _cancel = false;
    });
    try {
      final mask = await birefnetMask(_original!, (v) {
        if (_cancel || !mounted) throw StateError('cancelado');
        if (mounted && v - _download > 0.01 || v == 1) {
          setState(() => _download = v);
        }
      });
      if (mounted && !_cancel) setState(() => _mask = mask);
    } catch (e) {
      if (!_cancel) _message('No se pudo procesar: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _finish() async {
    final original = _original!;
    final recorder = ui.PictureRecorder();
    _paintCutout(Canvas(recorder), original, _mask!, _strokes);
    final picture = recorder.endRecording();
    final image = await picture.toImage(original.width, original.height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    final png = data!.buffer.asUint8List();
    if (!mounted) return;
    if (widget.canInsert) {
      Navigator.pop(context, png);
    } else {
      await Printing.sharePdf(bytes: png, filename: 'sin_fondo.png');
    }
  }

  void _start(Offset at) => setState(() {
        _redo.clear();
        // Tamaño en píxeles de la foto, proporcional a su resolución.
        _strokes.add((
          points: [at],
          size: _size * _original!.width / 1000,
          soft: _soft,
          erase: _tool == 1
        ));
      });

  @override
  Widget build(BuildContext context) {
    final original = _original, mask = _mask;
    final ready = mask != null && !_busy;
    final canvas = original == null
        ? Center(
            child: FilledButton.icon(
                onPressed: _pick,
                icon: const Icon(Icons.add_photo_alternate),
                label: const Text('Elegir foto')))
        : InteractiveViewer(
            maxScale: 12,
            panEnabled: _tool == 0,
            child: Center(
              child: FittedBox(
                child: GestureDetector(
                  onPanStart: ready && _tool != 0
                      ? (d) => _start(d.localPosition)
                      : null,
                  onPanUpdate: ready && _tool != 0
                      ? (d) => setState(() =>
                          _strokes.last.points.add(d.localPosition))
                      : null,
                  child: CustomPaint(
                    size: Size(original.width.toDouble(),
                        original.height.toDouble()),
                    painter:
                        _Preview(original, _compare ? null : mask, _strokes),
                  ),
                ),
              ),
            ),
          );
    final tools = ListView(padding: const EdgeInsets.all(12), children: [
      OutlinedButton(onPressed: _busy ? null : _pick, child: const Text('Cambiar foto')),
      FilledButton.icon(
          onPressed: original == null || _busy ? null : _remove,
          icon: const Icon(Icons.auto_fix_high),
          label: const Text('Eliminar fondo')),
      if (_busy) ...[
        const LinearProgressIndicator(),
        Text(_download < 1
            ? 'Descargando modelo (179 MB, una vez): ${(_download * 100).round()} %'
            : 'Procesando en tu equipo…'),
        TextButton(
            onPressed: _cancel ? null : () => setState(() => _cancel = true),
            child: Text(_cancel ? 'Cancelando…' : 'Cancelar')),
      ],
      SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, icon: Icon(Icons.pan_tool), tooltip: 'Mover'),
            ButtonSegment(
                value: 1, icon: Icon(Icons.auto_fix_off), tooltip: 'Borrar'),
            ButtonSegment(
                value: 2, icon: Icon(Icons.brush), tooltip: 'Restaurar'),
          ],
          selected: {_tool},
          onSelectionChanged: (s) => setState(() => _tool = s.first)),
      const Text('Tamaño del pincel'),
      Slider(
          value: _size,
          min: 5,
          max: 150,
          onChanged: (v) => setState(() => _size = v)),
      const Text('Suavidad del borde'),
      Slider(value: _soft, onChanged: (v) => setState(() => _soft = v)),
      Row(children: [
        IconButton(
            tooltip: 'Deshacer',
            icon: const Icon(Icons.undo),
            onPressed: _strokes.isEmpty
                ? null
                : () => setState(() => _redo.add(_strokes.removeLast()))),
        IconButton(
            tooltip: 'Rehacer',
            icon: const Icon(Icons.redo),
            onPressed: _redo.isEmpty
                ? null
                : () => setState(() => _strokes.add(_redo.removeLast()))),
      ]),
      SwitchListTile(
          title: const Text('Ver original'),
          value: _compare,
          onChanged: (v) => setState(() => _compare = v)),
      FilledButton(
          onPressed: ready ? _finish : null,
          child: Text(widget.canInsert ? 'Insertar en el lienzo' : 'Guardar PNG')),
    ]);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Scaffold(
      appBar: AppBar(title: const Text('Eliminar fondo')),
      body: SafeArea(
        child: wide
            ? Row(children: [
                Expanded(child: canvas),
                SizedBox(width: 270, child: tools),
              ])
            : Column(children: [
                Expanded(child: canvas),
                SizedBox(height: 260, child: tools),
              ]),
      ),
    );
  }
}

class _Preview extends CustomPainter {
  _Preview(this.original, this.mask, this.strokes);
  final ui.Image original;
  final ui.Image? mask;
  final List<_Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final m = mask;
    if (m == null) {
      canvas.drawImage(original, Offset.zero, Paint());
      return;
    }
    // Cuadros que representan la transparencia.
    final cell = size.width / 40;
    final grey = Paint()..color = const Color(0xFFD5D5D5);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    for (var row = 0; row * cell < size.height; row++) {
      for (var col = row % 2; col < 40; col += 2) {
        canvas.drawRect(Rect.fromLTWH(col * cell, row * cell, cell, cell), grey);
      }
    }
    _paintCutout(canvas, original, m, strokes);
  }

  @override
  bool shouldRepaint(_Preview old) => true;
}
