import '../editor/widgets/color_picker.dart';
import 'piece_painter.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/units.dart';
import '../../data/app_store.dart';
import '../../data/asset_store.dart';
import '../../data/project.dart';
import '../../domain/box/box_geometry.dart';
import '../../domain/box/separate_faces.dart';
import '../../domain/design/design.dart';
import '../../domain/layout/sheet_plan.dart';
import 'export_page.dart';
import 'sheet_painter.dart';

/// Visor previo al PDF con acomodo manual.
class ViewerPage extends StatefulWidget {
  const ViewerPage(
      {super.key,
      required this.store,
      required this.project,
      required this.net,
      required this.design});
  final AppStore store;
  final Project project;
  final BoxNet net;
  final Design design;
  @override
  State<ViewerPage> createState() => _ViewerPageState();
}

class _ViewerPageState extends State<ViewerPage> {
  final _images = <String, ui.Image>{};
  late final _parts = widget.store.loadParts(widget.project);
  late final SheetRenderer _r =
      SheetRenderer(widget.net, _parts, widget.design, _images);
  late Sheet _full;
  late List<Sheet> _sheets;
  bool _split = false, _ready = false, _busy = false;
  int _page = 0;
  PlacedPiece? _sel;

  Sheet get _sheet => _split ? _sheets[_page] : _full;

  @override
  void initState() {
    super.initState();
    final saved = widget.store.loadSheets(widget.project.id);
    _full = saved?.$1 ?? (Sheet(shortSide: 297, longSide: 420));
    if (saved == null) {
      _full.pieces.add(
          PlacedPiece('net', _full.width / 2, _full.height / 2));
      _fit();
    }
    _sheets = saved?.$2 ?? [Sheet()];
    // Si las pestañas o medidas cambiaron y ya no cabe, se vuelve a ajustar.
    if (saved != null && _outside(_full.pieces.first)) _fit();
    AssetStore().loadAll(widget.design).then((loaded) {
      if (!mounted) return;
      setState(() {
        _images.addAll(loaded);
        _ready = true;
      });
    });
  }

  @override
  void dispose() {
    for (final i in _images.values) {
      i.dispose();
    }
    super.dispose();
  }

  void _change(VoidCallback f) {
    setState(f);
    widget.store.saveSheets(widget.project.id, _full, _sheets);
  }

  /// Plantilla completa: reduce solo si no cabe; prueba también girada.
  void _fit() {
    final p = _full.pieces.first;
    final (w, h) = _r.size('net');
    double scaleFor(double pw, double ph) => math.min(
        1, math.min((_full.width - 16) / pw, (_full.height - 24) / ph));
    final upright = scaleFor(w, h), turned = scaleFor(h, w);
    p.rot = turned > upright ? 90 : 0;
    p.scale = math.max(upright, turned);
    p.x = _full.width / 2;
    p.y = (_full.height - 8) / 2;
  }

  bool _outside(PlacedPiece p) {
    final (w, h) = _r.size(p.id);
    final (ew, eh) = p.extent(w, h);
    return p.x - ew / 2 < -0.1 ||
        p.y - eh / 2 < -0.1 ||
        p.x + ew / 2 > _sheet.width + 0.1 ||
        p.y + eh / 2 > _sheet.height + 0.1;
  }

  /// La pieza superior bajo el punto (en mm).
  PlacedPiece? _hit(Offset at) {
    for (final p in _sheet.pieces.reversed) {
      final (w, h) = _r.size(p.id);
      final (ew, eh) = p.extent(w, h);
      if ((at.dx - p.x).abs() <= ew / 2 && (at.dy - p.y).abs() <= eh / 2) {
        return p;
      }
    }
    return null;
  }

  Future<void> _customSize() async {
    var w = Unit.mm.format(_sheet.width), h = Unit.mm.format(_sheet.height);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
              initialValue: w,
              decoration: const InputDecoration(labelText: 'Ancho (mm)'),
              onChanged: (v) => w = v),
          TextFormField(
              initialValue: h,
              decoration: const InputDecoration(labelText: 'Alto (mm)'),
              onChanged: (v) => h = v),
        ]),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Aplicar')),
        ],
      ),
    );
    final a = parseMeasure(w), b = parseMeasure(h);
    if (ok != true || a == null || b == null) return;
    if (math.min(a, b) < 50 || math.max(a, b) > 1200) return;
    _change(() {
      _sheet.shortSide = math.min(a, b);
      _sheet.longSide = math.max(a, b);
      _sheet.landscape = a > b;
      if (!_split) _fit();
    });
  }

  void _editLines() {
    final l = _r.lines;
    showModalBottomSheet<void>(
      context: context,
      barrierColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(builder: (context, local) {
        void change(VoidCallback edit) {
          if (mounted) setState(edit);
          if (context.mounted) local(() {});
        }

        Widget row(String name, int color, double width,
                void Function(int) setColor, void Function(double) setWidth) =>
            Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                TextButton.icon(
                  icon: Icon(Icons.circle, color: Color(color)),
                  label: Text('Color de $name'),
                  onPressed: () => showColorPicker(context,
                      color: color,
                      onChanged: (c, _) => change(() => setColor(c))),
                ),
                const SizedBox(width: 12),
                // Muestra del grosor, ampliada.
                Expanded(
                    child: Container(height: width * 8, color: Color(color))),
              ]),
              Row(children: [
                Text('${width.toStringAsFixed(2)} mm'),
                Expanded(
                    child: Slider(
                        value: width,
                        min: 0.1,
                        max: 1.5,
                        divisions: 28,
                        onChanged: (v) => change(() => setWidth(v)))),
              ]),
            ]);

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              row('corte', l.cut, l.cutWidth, (c) => l.cut = c,
                  (v) => l.cutWidth = v),
              row('doblez', l.fold, l.foldWidth, (c) => l.fold = c,
                  (v) => l.foldWidth = v),
              TextButton(
                  onPressed: () => change(() {
                        final d = LineStyle();
                        l.cut = d.cut;
                        l.fold = d.fold;
                        l.cutWidth = d.cutWidth;
                        l.foldWidth = d.foldWidth;
                      }),
                  child: const Text('Restablecer líneas')),
            ]),
          ),
        );
      }),
    );
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      const k = 200 / 25.4; // 200 ppp
      final doc = pw.Document();
      for (final sheet in _split ? _sheets : [_full]) {
        final recorder = ui.PictureRecorder();
        _r.paintSheet(Canvas(recorder), sheet, k);
        final picture = recorder.endRecording();
        final image = await picture.toImage(
            (sheet.width * k).round(), (sheet.height * k).round());
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        picture.dispose();
        final png = pw.MemoryImage(data!.buffer.asUint8List());
        doc.addPage(pw.Page(
          pageFormat: PdfPageFormat(
              sheet.width * PdfPageFormat.mm, sheet.height * PdfPageFormat.mm),
          margin: pw.EdgeInsets.zero,
          build: (_) =>
              pw.SizedBox.expand(child: pw.Image(png, fit: pw.BoxFit.fill)),
        ));
      }
      await Printing.sharePdf(
          bytes: await doc.save(), filename: '${widget.project.name}.pdf');
    } catch (error) {
      messenger.showSnackBar(
          SnackBar(content: Text('No se pudo crear el PDF: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _preview() => LayoutBuilder(builder: (context, box) {
        final k = math.min((box.maxWidth - 16) / _sheet.width,
            (box.maxHeight - 16) / _sheet.height);
        final origin = Offset((box.maxWidth - _sheet.width * k) / 2,
            (box.maxHeight - _sheet.height * k) / 2);
        return GestureDetector(
          onTapDown: (d) => setState(
              () => _sel = _hit((d.localPosition - origin) / k)),
          onPanStart: (d) => setState(
              () => _sel = _hit((d.localPosition - origin) / k)),
          onPanUpdate: (d) {
            final p = _sel;
            if (p == null) return;
            setState(() {
              p.x = (p.x + d.delta.dx / k).clamp(0, _sheet.width).toDouble();
              p.y = (p.y + d.delta.dy / k).clamp(0, _sheet.height).toDouble();
            });
          },
          onPanEnd: (_) => _change(() {}),
          child: CustomPaint(
              size: Size.infinite,
              painter: _SheetPainter(_r, _sheet, origin, k, _sel)),
        );
      });

  Widget _icon(IconData i, String tip, VoidCallback? onTap) =>
      IconButton(icon: Icon(i), tooltip: tip, onPressed: onTap);

  @override
  Widget build(BuildContext context) {
    final sel = _sheet.pieces.contains(_sel) ? _sel : null;
    final used = {
      for (final s in _sheets)
        for (final p in s.pieces) p.id
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Visor PDF'), actions: [
        IconButton(
            tooltip: 'Líneas de corte y doblez',
            icon: const Icon(Icons.line_weight),
            onPressed: _editLines),
        _icon(Icons.grid_view, 'Mosaico 1:1 en varias hojas', () {
          Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => ExportPage(
                      store: widget.store,
                      project: widget.project,
                      net: widget.net,
                      design: widget.design,
                      lines: _r.lines)));
        }),
        FilledButton.icon(
            onPressed: _ready && !_busy ? _export : null,
            icon: const Icon(Icons.picture_as_pdf),
            label: Text(_busy ? 'Creando…' : 'Generar PDF')),
        const SizedBox(width: 8),
      ]),
      body: SafeArea(
        child: Column(children: [
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Plantilla completa')),
              ButtonSegment(value: true, label: Text('Varias hojas')),
            ],
            selected: {_split},
            onSelectionChanged: (s) => setState(() {
              _split = s.first;
              _sel = null;
            }),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final e in papers.entries)
                TextButton(
                    onPressed: () => _change(() {
                          _sheet.shortSide = e.value.$1;
                          _sheet.longSide = e.value.$2;
                          if (!_split) _fit();
                        }),
                    child: Text(e.key)),
              TextButton(
                  onPressed: _customSize, child: const Text('Otro tamaño')),
              _icon(Icons.screen_rotation, 'Vertical u horizontal',
                  () => _change(() {
                        _sheet.landscape = !_sheet.landscape;
                        if (!_split) _fit();
                      })),
              if (!_split) ...[
                TextButton(
                    onPressed: () => _change(_fit),
                    child: const Text('Ajustar a la hoja')),
                TextButton(
                    onPressed: () =>
                        _change(() => _full.pieces.first.scale = 1),
                    child: const Text('Tamaño real')),
              ],
            ]),
          ),
          if (_split)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var i = 0; i < _sheets.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                        label: Text('Hoja ${i + 1}'),
                        selected: i == _page,
                        onSelected: (_) => setState(() => _page = i)),
                  ),
                _icon(Icons.add, 'Agregar hoja', () => _change(() {
                      _sheets.add(Sheet());
                      _page = _sheets.length - 1;
                    })),
                _icon(Icons.copy, 'Duplicar hoja', () => _change(() {
                      _sheets.insert(_page + 1, _sheet.copy());
                      _page++;
                    })),
                _icon(
                    Icons.arrow_back,
                    'Mover hoja antes',
                    _page == 0
                        ? null
                        : () => _change(() {
                              _sheets.insert(
                                  _page - 1, _sheets.removeAt(_page));
                              _page--;
                            })),
                _icon(
                    Icons.arrow_forward,
                    'Mover hoja después',
                    _page == _sheets.length - 1
                        ? null
                        : () => _change(() {
                              _sheets.insert(
                                  _page + 1, _sheets.removeAt(_page));
                              _page++;
                            })),
                _icon(
                    Icons.delete_outline,
                    'Eliminar hoja',
                    _sheets.length == 1
                        ? null
                        : () => _change(() {
                              _sheets.removeAt(_page);
                              _page = math.min(_page, _sheets.length - 1);
                            })),
              ]),
            ),
          Expanded(
              child: _ready
                  ? _preview()
                  : const Center(child: CircularProgressIndicator())),
          if (_sheet.pieces.any(_outside))
            const Text('Hay piezas que se salen de la hoja y saldrán cortadas.',
                style: TextStyle(color: Colors.orange)),
          if (_sheet.pieces.any((p) => (p.scale - 1).abs() > 0.001))
            Text(
                'Escala distinta de 100 %: las medidas impresas no serán reales.'
                '${_split ? '' : ' (${(_full.pieces.first.scale * 100).round()} %)'}',
                style: const TextStyle(color: Colors.orange)),
          if (_split && sel != null)
            Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _icon(Icons.rotate_90_degrees_cw, 'Girar 90°',
                      () => _change(() => sel.rot = (sel.rot + 90) % 360)),
                  _icon(Icons.rotate_right, 'Girar 15°',
                      () => _change(() => sel.rot = (sel.rot + 15) % 360)),
                  _icon(
                      Icons.remove,
                      'Reducir',
                      () => _change(() =>
                          sel.scale = math.max(0.2, sel.scale - 0.05))),
                  Text('${(sel.scale * 100).round()} %'),
                  _icon(
                      Icons.add,
                      'Ampliar',
                      () => _change(
                          () => sel.scale = math.min(3, sel.scale + 0.05))),
                  TextButton(
                      onPressed: () => _change(() => sel.scale = 1),
                      child: const Text('100 %')),
                  PopupMenuButton<int>(
                    tooltip: 'Mover a otra hoja',
                    icon: const Icon(Icons.drive_file_move),
                    onSelected: (i) => _change(() {
                      _sheet.pieces.remove(sel);
                      final target = _sheets[i];
                      sel.x = target.width / 2;
                      sel.y = target.height / 2;
                      target.pieces.add(sel);
                      _page = i;
                    }),
                    itemBuilder: (_) => [
                      for (var i = 0; i < _sheets.length; i++)
                        if (i != _page)
                          PopupMenuItem(
                              value: i, child: Text('Hoja ${i + 1}')),
                    ],
                  ),
                  _icon(Icons.close, 'Quitar de la hoja',
                      () => _change(() => _sheet.pieces.remove(sel))),
                ]),
          if (_split)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                const Padding(
                    padding: EdgeInsets.all(8), child: Text('Agregar cara:')),
                for (final id in mainFaces)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: ActionChip(
                      avatar:
                          used.contains(id.name) ? const Icon(Icons.check) : null,
                      label: Text(id.label),
                      onPressed: () => _change(() {
                        final piece = PlacedPiece(
                            id.name, _sheet.width / 2, _sheet.height / 2);
                        _sheet.pieces.add(piece);
                        _sel = piece;
                      }),
                    ),
                  ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _SheetPainter extends CustomPainter {
  _SheetPainter(this.r, this.sheet, this.origin, this.k, this.selected);
  final SheetRenderer r;
  final Sheet sheet;
  final Offset origin;
  final double k;
  final PlacedPiece? selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(origin.dx, origin.dy);
    r.paintSheet(canvas, sheet, k);
    final s = selected;
    if (s != null && sheet.pieces.contains(s)) {
      final (w, h) = r.size(s.id);
      final (ew, eh) = s.extent(w, h);
      canvas.drawRect(
          Rect.fromCenter(
              center: Offset(s.x * k, s.y * k),
              width: ew * k,
              height: eh * k),
          Paint()
            ..color = const Color(0xFF7C4DFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(_SheetPainter old) => true;
}
