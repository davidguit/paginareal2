import 'package:flutter/material.dart';
import '../../../domain/design/design.dart';
import 'color_picker.dart';
import 'tool_panels.dart';

const _off = <String, dynamic>{
  'shadow': 0.0, 'glow': 0.0, 'outline': 0.0, 'depth': 0.0, 'hollow': false,
  'color2': 0,
};

const _presets = <String, Map<String, dynamic>>{
  'Ninguno': {},
  'Sombra': {'shadow': 1.2, 'shadowBlur': 1.0},
  'Neón': {'glow': 3.0, 'glowColor': 0xFF00E5FF, 'color': 0xFFFFFFFF},
  'Resplandor': {'glow': 2.0, 'glowColor': 0xFFFFC107},
  'Contorno': {'outline': 0.6, 'outlineColor': 0xFF000000},
  'Hueco': {'hollow': true, 'outline': 0.4},
  '3D': {'depth': 1.5},
  'Dorado': {'color': 0xFFFFF0B0, 'color2': 0xFF9C7A14, 'depth': 0.6},
  'Degradado': {'color': 0xFFFF6F00, 'color2': 0xFFD500F9},
};

class EffectsSection extends StatelessWidget {
  const EffectsSection(
      {super.key,
      required this.el,
      required this.patch,
      required this.newTag});
  final El el;
  final void Function(Map<String, dynamic>, [String?]) patch;
  final VoidCallback newTag;

  @override
  Widget build(BuildContext context) {
    Widget slider(String label, String key, double value, double max) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$label: ${value.toStringAsFixed(1)} mm'),
          Slider(
              value: value.clamp(0, max).toDouble(),
              max: max,
              onChangeStart: (_) => newTag(),
              onChanged: (v) => patch({key: v}, 'slider')),
        ]);
    Widget color(String label, String key, int value) => TextButton.icon(
          icon: Icon(Icons.circle, color: Color(value)),
          label: Text(label),
          onPressed: () {
            newTag();
            showColorPicker(context,
                color: value,
                onChanged: (c, _) => patch({key: c}, 'slider'));
          },
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      panelTitle(context, 'Efectos de texto'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in _presets.entries)
          ActionChip(
              label: Text(e.key),
              onPressed: () => patch({..._off, ...e.value})),
      ]),
      const SizedBox(height: 8),
      slider('Resplandor', 'glow', el.glow, 8),
      color('Color del resplandor', 'glowColor', el.glowColor),
      slider('Sombra (distancia)', 'shadow', el.shadow, 6),
      slider('Sombra (desenfoque)', 'shadowBlur', el.shadowBlur, 6),
      color('Color de sombra', 'shadowColor', el.shadowColor),
      slider('Contorno', 'outline', el.outline, 3),
      color('Color de contorno', 'outlineColor', el.outlineColor),
      slider('Profundidad 3D', 'depth', el.depth, 5),
    ]);
  }
}

/// Contorno que sigue la silueta de una imagen con transparencia.
class ImageOutlineSection extends StatelessWidget {
  const ImageOutlineSection(
      {super.key,
      required this.el,
      required this.patch,
      required this.newTag});
  final El el;
  final void Function(Map<String, dynamic>, [String?]) patch;
  final VoidCallback newTag;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        panelTitle(context, 'Contorno de imagen'),
        Wrap(spacing: 6, children: [
          ActionChip(
              label: const Text('Sin contorno'),
              onPressed: () => patch({'outline': 0.0})),
          ActionChip(
              label: const Text('Sticker'),
              onPressed: () =>
                  patch({'outline': 2.5, 'outlineColor': 0xFFFFFFFF})),
        ]),
        Text('Grosor: ${el.outline.toStringAsFixed(1)} mm'),
        Slider(
            value: el.outline.clamp(0, 8).toDouble(),
            max: 8,
            onChangeStart: (_) => newTag(),
            onChanged: (v) => patch({'outline': v}, 'slider')),
        TextButton.icon(
          icon: Icon(Icons.circle, color: Color(el.outlineColor)),
          label: const Text('Color del contorno (HEX)'),
          onPressed: () {
            newTag();
            showColorPicker(context,
                color: el.outlineColor,
                onChanged: (c, _) => patch({'outlineColor': c}, 'slider'));
          },
        ),
      ]);
}
