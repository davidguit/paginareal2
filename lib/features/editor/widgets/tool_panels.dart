import 'package:flutter/material.dart';
import '../../../domain/design/design.dart';

const shapes = {
  'rect': ('Rectángulo', Icons.crop_square),
  'ellipse': ('Círculo', Icons.circle_outlined),
  'triangle': ('Triángulo', Icons.change_history),
  'star': ('Estrella', Icons.star_border),
  'line': ('Línea', Icons.horizontal_rule),
  'arrow': ('Flecha', Icons.arrow_right_alt),
  'roundRect': ('Redondeado', Icons.check_box_outline_blank),
  'diamond': ('Rombo', Icons.diamond_outlined),
  'pentagon': ('Pentágono', Icons.pentagon_outlined),
  'hexagon': ('Hexágono', Icons.hexagon_outlined),
  'heart': ('Corazón', Icons.favorite_border),
};

/// (etiqueta, texto inicial, tamaño relativo, negrita)
const textPresets = [
  ('Agregar título', 'Título', 1.8, true),
  ('Agregar subtítulo', 'Subtítulo', 1.2, true),
  ('Agregar texto', 'Tu texto', 0.8, false),
];

Widget panelTitle(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Text(text,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.bold)),
    );

class ShapesPanel extends StatelessWidget {
  const ShapesPanel({super.key, required this.onPick});
  final void Function(String type) onPick;

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(12), children: [
        panelTitle(context, 'Elementos'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in shapes.entries)
            SizedBox(
              width: 108,
              height: 84,
              child: OutlinedButton(
                onPressed: () => onPick(s.key),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(s.value.$2, size: 30),
                  Text(s.value.$1, style: const TextStyle(fontSize: 11)),
                ]),
              ),
            ),
        ]),
      ]);
}

class TextPanel extends StatelessWidget {
  const TextPanel({super.key, required this.onPick});
  final void Function(String text, double scale, bool bold) onPick;

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(12), children: [
        panelTitle(context, 'Texto'),
        for (final (label, text, scale, bold) in textPresets)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: () => onPick(text, scale, bold),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(label,
                    style: TextStyle(
                        fontSize: 12 + scale * 4,
                        fontWeight:
                            bold ? FontWeight.bold : FontWeight.normal)),
              ),
            ),
          ),
      ]);
}

class LayersPanel extends StatelessWidget {
  const LayersPanel({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onMove,
  });
  final List<El> items;
  final String? selected;
  final void Function(String id) onSelect;
  final void Function(int index, int step) onMove;

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(12), children: [
        panelTitle(context, 'Capas'),
        if (items.isEmpty) const Text('Esta cara no tiene capas.'),
        for (var i = items.length - 1; i >= 0; i--)
          DragTarget<int>(
            onAcceptWithDetails: (d) => onMove(d.data, i - d.data),
            builder: (context, _, __) => LongPressDraggable<int>(
              data: i,
              feedback: Material(
                  child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(items[i].name))),
              child: ListTile(
            dense: true,
            contentPadding: const EdgeInsets.only(left: 8),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            selected: items[i].id == selected,
            selectedTileColor:
                Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
            title: Text(items[i].name, overflow: TextOverflow.ellipsis),
            subtitle: items[i].hidden || items[i].locked
                ? Text([
                    if (items[i].hidden) 'Oculta',
                    if (items[i].locked) 'Bloqueada'
                  ].join(' · '))
                : null,
            onTap: () => onSelect(items[i].id),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                  icon: const Icon(Icons.arrow_upward, size: 18),
                  tooltip: 'Subir',
                  onPressed: () => onMove(i, 1)),
              IconButton(
                  icon: const Icon(Icons.arrow_downward, size: 18),
                  tooltip: 'Bajar',
                  onPressed: () => onMove(i, -1)),
            ]),
          ),
            ),
          ),
      ]);
}
