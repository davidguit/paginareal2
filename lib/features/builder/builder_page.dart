import 'package:flutter/material.dart';
import '../../core/units.dart';
import '../../data/app_store.dart';
import '../../data/project.dart';
import '../../domain/box/box_geometry.dart';
import '../editor/editor_page.dart';
import 'flaps_section.dart';
import 'net_painter.dart';
import '../../domain/box/separate_faces.dart';

class BuilderPage extends StatefulWidget {
  const BuilderPage({super.key, required this.store, required this.project});
  final AppStore store;
  final Project project;
  @override
  State<BuilderPage> createState() => _BuilderPageState();
}

class _BuilderPageState extends State<BuilderPage> {
  static const _labels = ['Ancho', 'Alto', 'Profundidad'];
  late final List<TextEditingController> _fields;
  late Map<PanelId, FacePart> _parts = widget.store.loadParts(widget.project);
  late BoxSpec _spec;
  BoxNet? _net;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.project;
    _spec = BoxSpec(width: p.width, height: p.height, depth: p.depth);
    _fields = [
      for (final v in [p.width, p.height, p.depth])
        TextEditingController(text: Unit.mm.format(v))
    ];
    _error = _spec.validate();
    if (_error == null) _net = BoxNet.from(_spec, _parts);
  }

  void _onParts(Map<PanelId, FacePart> parts) {
    setState(() {
      _parts = parts;
      _net = BoxNet.from(_spec, parts);
    });
    widget.store.saveParts(widget.project.id, parts);
  }

  @override
  void dispose() {
    for (final c in _fields) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _apply() async {
    final v = [for (final c in _fields) parseMeasure(c.text)];
    if (v.contains(null)) {
      setState(() => _error = 'Todas las medidas deben ser mayores que 0.');
      return;
    }
    final s = BoxSpec(width: v[0]!, height: v[1]!, depth: v[2]!);
    final error = s.validate();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final updated = widget.project
        .copyWith(width: s.width, height: s.height, depth: s.depth);
    await widget.store.update(updated);
    if (!mounted) return;
    setState(() {
      _error = null;
      _spec = s;
      _parts = widget.store.loadParts(updated);
      _net = BoxNet.from(s, _parts);
    });
  }

  @override
  Widget build(BuildContext context) {
    final net = _net;
    return Scaffold(
      appBar: AppBar(title: Text(widget.project.name), actions: [
        if (net != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                      builder: (_) => EditorPage(
                          store: widget.store,
                          project: widget.project,
                          net: net))),
              icon: const Icon(Icons.brush),
              label: const Text('DISEÑAR'),
            ),
          ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _DimensionsPanel(
            child: Wrap(spacing: 12, runSpacing: 8, children: [
          for (var i = 0; i < _fields.length; i++)
            SizedBox(
              width: 140,
              child: TextField(
                controller: _fields[i],
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: _labels[i], suffixText: 'mm'),
              ),
            ),
        ])),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: _apply, child: const Text('Generar y guardar')),
        if (_error != null)
          Text(_error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (net != null) ...[
          const SizedBox(height: 12),
          Text('Plano: ${net.width.toStringAsFixed(1)} × '
              '${net.height.toStringAsFixed(1)} mm. Rojo: corte. Azul: doblez.'),
          const SizedBox(height: 8),
          Container(
            height: MediaQuery.sizeOf(context).height * 0.6,
            color: Colors.white,
            child: InteractiveViewer(
              maxScale: 8,
              child: CustomPaint(
                  size: Size.infinite, painter: NetPainter(net)),
            ),
          ),
          for (final id in PanelId.values.take(6))
            Text('${id.label}: ${net.panel(id).width.toStringAsFixed(1)} × '
                '${net.panel(id).height.toStringAsFixed(1)} mm'),
          TextButton.icon(
              onPressed: () => _onParts({
                    for (final e in _parts.entries)
                      e.key: e.value.copyWith(flaps: const {})
                  }),
              icon: const Icon(Icons.layers_clear),
              label: const Text('Quitar todas las pestañas')),
          FlapsSection(
              store: widget.store,
              projectId: widget.project.id,
              net: net,
              parts: _parts,
              onChanged: _onParts),
        ],
      ]),
    );
  }
}

/// Recuadro lavanda tipo cristal, solo para las medidas de la caja.
class _DimensionsPanel extends StatelessWidget {
  const _DimensionsPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: color, width: width));
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xCCF1EBFF), Color(0x99C9B6FF)]),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xCCFFFFFF), width: 1.5),
        boxShadow: const [
          BoxShadow(
              color: Color(0x337C4DFF), blurRadius: 22, offset: Offset(0, 8))
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
            inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: const Color(0xE6FFFFFF),
                floatingLabelStyle: const TextStyle(color: Color(0xFF5B2FD6)),
                enabledBorder: border(const Color(0x667C4DFF)),
                focusedBorder: border(const Color(0xFF7C4DFF), 2))),
        child: child,
      ),
    );
  }
}
