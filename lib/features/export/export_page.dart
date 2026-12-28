import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../../core/units.dart';
import '../../data/asset_store.dart';
import '../../domain/box/box_geometry.dart';
import '../../domain/design/design.dart';
import '../../domain/layout/sheet_layout.dart';
import '../../data/app_store.dart';
import '../../domain/box/separate_faces.dart';
import 'pdf_export.dart';
import 'piece_painter.dart';
import '../../data/project.dart';

class ExportPage extends StatefulWidget {
  const ExportPage(
      {super.key,
      required this.store,
      required this.project,
      required this.net,
      required this.design,
      this.lines});
  final AppStore store;
  final Project project;
  final BoxNet net;
  final Design design;
  final LineStyle? lines;
  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  final _fields = [
    for (final v in ['297', '420', '8']) TextEditingController(text: v)
  ];
  bool _separate = false, _busy = false, _onePerSheet = true;
  double _dpi = 300;
  late final Map<PanelId, FacePart> _parts =
      widget.store.loadParts(widget.project);

  @override
  void dispose() {
    for (final c in _fields) {
      c.dispose();
    }
    super.dispose();
  }

  List<Piece> get _pieces {
    if (!_separate) {
      return [Piece(netId, widget.net.width, widget.net.height)];
    }
    return [
      for (final e in _parts.entries)
        if (e.value.included)
          () {
            final p = widget.net.panel(e.key);
            final s = FaceShape(p.width, p.height, e.value.flaps);
            return Piece(e.key.name, s.width, s.height);
          }()
    ];
  }

  String _flapsText(FacePart part) => part.flaps.isEmpty
      ? 'sin pestañas'
      : part.flaps.entries
          .map((e) =>
              '${const ['arriba', 'derecha', 'abajo', 'izquierda'][e.key.index]} '
              '${Unit.mm.format(e.value)} mm')
          .join(', ');

  /// (ancho, alto, margen, hojas) o null si los datos no sirven.
  (double, double, double, List<List<Placement>>)? get _plan {
    final w = parseMeasure(_fields[0].text), h = parseMeasure(_fields[1].text);
    final m = double.tryParse(_fields[2].text.replaceAll(',', '.'));
    if (w == null || h == null || m == null || m < 0 || _pieces.isEmpty) {
      return null;
    }
    if (w - 2 * m < 100 || h - 2 * m < 40 || w > 2000 || h > 2000) return null;
    return (
      w,
      h,
      m,
      [
        for (final group in _separate && _onePerSheet
            ? [
                for (final p in _pieces) [p]
              ]
            : [_pieces])
          ...layoutPieces(group,
              width: w - 2 * m, height: h - 2 * m - rulerSpace)
      ]
    );
  }

  Future<void> _export() async {
    final plan = _plan;
    if (plan == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final images = <String, ui.Image>{};
    try {
      final store = AssetStore();
      for (final list in widget.design.values) {
        for (final e in list) {
          final name = e.asset;
          if (name == null || images.containsKey(name)) continue;
          final img = await store.load(name);
          if (img == null) throw StateError('Falta una imagen del diseño.');
          images[name] = img;
        }
      }
      final (w, h, m, pages) = plan;
      final bytes = await PdfExporter(widget.net, widget.design, images, _dpi, _parts,
          widget.lines)
          .build(pages, width: w, height: h, margin: m);
      await Printing.sharePdf(bytes: bytes, filename: '${widget.project.name}.pdf');
    } catch (error) {
      debugPrint('Error al exportar: $error');
      messenger.showSnackBar(
          SnackBar(content: Text('No se pudo crear el PDF: $error')));
    } finally {
      for (final i in images.values) {
        i.dispose();
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(title: const Text('Exportar PDF a tamaño real')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final (i, label) in ['Ancho de hoja', 'Alto de hoja', 'Margen']
              .indexed)
            SizedBox(
              width: 150,
              child: TextField(
                controller: _fields[i],
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    InputDecoration(labelText: label, suffixText: 'mm'),
                onChanged: (_) => setState(() {}),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Plano completo')),
            ButtonSegment(value: true, label: Text('Caras separadas')),
          ],
          selected: {_separate},
          onSelectionChanged: (s) => setState(() => _separate = s.first),
        ),
        if (_separate) ...[
          const SizedBox(height: 12),
          for (final e in _parts.entries)
            CheckboxListTile(
              dense: true,
              title: Text(e.key.label),
              subtitle: Text(_flapsText(e.value)),
              value: e.value.included,
              onChanged: (v) {
                setState(() => _parts[e.key] = e.value.copyWith(included: v));
                widget.store.saveParts(widget.project.id, _parts);
              },
            ),
          SwitchListTile(
            title: const Text('Una cara por hoja'),
            value: _onePerSheet,
            onChanged: (v) => setState(() => _onePerSheet = v),
          ),
        ],
        const SizedBox(height: 16),
        SegmentedButton<double>(
          segments: const [
            ButtonSegment(value: 150, label: Text('150 ppp (prueba)')),
            ButtonSegment(value: 300, label: Text('300 ppp')),
          ],
          selected: {_dpi},
          onSelectionChanged: (s) => setState(() => _dpi = s.first),
        ),
        const SizedBox(height: 16),
        Text(plan == null
            ? 'Revisa las medidas: el área útil debe medir al menos 100 × 40 mm y elegir alguna cara.'
            : 'Se crearán ${plan.$4.length} hoja(s), sin escalar las piezas.'),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: plan == null || _busy ? null : _export,
          icon: const Icon(Icons.picture_as_pdf),
          label: Text(_busy ? 'Generando…' : 'Generar y compartir PDF'),
        ),
      ]),
    );
  }
}
