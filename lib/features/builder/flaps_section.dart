import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/units.dart';
import '../../data/app_store.dart';
import '../../data/asset_store.dart';
import '../../domain/box/box_geometry.dart';
import '../../domain/box/separate_faces.dart';
import '../../domain/design/design.dart';
import '../export/piece_painter.dart';

const _sideNames = ['Arriba', 'Derecha', 'Abajo', 'Izquierda'];

/// Pestañas de cada cara, junto a las medidas de la caja.
class FlapsSection extends StatefulWidget {
  const FlapsSection(
      {super.key,
      required this.store,
      required this.projectId,
      required this.net,
      required this.parts,
      required this.onChanged});
  final Map<PanelId, FacePart> parts;
  final void Function(Map<PanelId, FacePart>) onChanged;
  final AppStore store;
  final String projectId;
  final BoxNet net;
  @override
  State<FlapsSection> createState() => _FlapsSectionState();
}

class _FlapsSectionState extends State<FlapsSection> {
  Map<PanelId, FacePart> get _parts => widget.parts;
  late final Design _design = widget.store.loadDesign(widget.projectId);
  final _images = <String, ui.Image>{};
  PanelId _face = PanelId.front;
  int _rev = 0;
  Map<PanelId, FacePart>? _sent; // refresca los campos al tocar la vista previa

  @override
  void initState() {
    super.initState();
    AssetStore().loadAll(_design).then((loaded) {
      if (mounted) setState(() => _images.addAll(loaded));
    });
  }

  @override
  void dispose() {
    for (final i in _images.values) {
      i.dispose();
    }
    super.dispose();
  }

  FacePart get _part => _parts[_face]!;

  void _set(Side side, double? size) {
    final flaps = {..._part.flaps};
    if (size == null) {
      flaps.remove(side);
    } else {
      flaps[side] = size.clamp(1, 100).toDouble();
    }
    _sent = {..._parts, _face: _part.copyWith(flaps: flaps)};
    widget.onChanged(_sent!);
  }

  @override
  void didUpdateWidget(FlapsSection old) {
    super.didUpdateWidget(old);
    // Un cambio externo (restaurar o medidas) refresca los campos.
    if (!identical(widget.parts, _sent) && widget.parts != old.parts) _rev++;
  }

  void _toggle(Side side) {
    _set(side, _part.flaps.containsKey(side) ? null : 15);
    _rev++;
  }

  Widget _preview(PanelId id, {void Function(Side)? onSide}) {
    final panel = widget.net.panel(id);
    final shape = FaceShape(panel.width, panel.height, _parts[id]!.flaps);
    return LayoutBuilder(builder: (context, box) {
      final k = math.min((box.maxWidth - 12) / shape.width,
          (box.maxHeight - 12) / shape.height);
      final origin = Offset((box.maxWidth - shape.width * k) / 2,
          (box.maxHeight - shape.height * k) / 2);
      return GestureDetector(
        behavior: onSide == null ? null : HitTestBehavior.opaque,
        onTapUp: onSide == null
            ? null
            : (d) {
                // El lado más cercano al toque.
                final p = (d.localPosition - origin) / k;
                final distances = [
                  (p.dy - shape.top).abs(),
                  (p.dx - shape.left - panel.width).abs(),
                  (p.dy - shape.top - panel.height).abs(),
                  (p.dx - shape.left).abs(),
                ];
                final best = distances.reduce(math.min);
                onSide(Side.values[distances.indexOf(best)]);
              },
        child: CustomPaint(
          size: Size.infinite,
          painter: _PiecePainter(
              panel, shape, _design, _images, origin, k),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(height: 32),
        Text('Pestañas de cada cara',
            style: Theme.of(context).textTheme.titleLarge),
        const Text(
            'Para imprimir caras separadas. Escribe el largo en mm (vacío = sin pestaña) o toca un lado del dibujo.'),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final id in mainFaces)
            ChoiceChip(
              label: Text(id.label),
              selected: id == _face,
              onSelected: (_) => setState(() => _face = id),
            ),
        ]),
        Container(
          height: 280,
          margin: const EdgeInsets.symmetric(vertical: 8),
          color: const Color(0xFF3A3A46),
          child: _preview(_face, onSide: _toggle),
        ),
        Wrap(spacing: 12, runSpacing: 8, children: [
          for (final side in Side.values)
            SizedBox(
              width: 140,
              child: TextFormField(
                key: ValueKey('${_face.name}${side.name}$_rev'),
                initialValue: _part.flaps[side] == null
                    ? ''
                    : Unit.mm.format(_part.flaps[side]!),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: _sideNames[side.index], suffixText: 'mm'),
                onChanged: (t) => _set(side, parseMeasure(t)),
              ),
            ),
        ]),
      ]);
}

class _PiecePainter extends CustomPainter {
  _PiecePainter(
      this.panel, this.shape, this.design, this.images, this.origin, this.k);
  final Panel panel;
  final FaceShape shape;
  final Design design;
  final Map<String, ui.Image> images;
  final Offset origin;
  final double k;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(origin.dx, origin.dy);
    // Fondo blanco de las pestañas.
    final outline = Path()
      ..addPolygon([
        for (final (a, _) in shape.cuts) Offset(a.x * k, a.y * k),
      ], true);
    canvas.drawPath(outline, Paint()..color = Colors.white);
    paintSeparateFace(canvas, panel, shape, design, images, k);
  }

  @override
  bool shouldRepaint(_PiecePainter old) => true;
}
