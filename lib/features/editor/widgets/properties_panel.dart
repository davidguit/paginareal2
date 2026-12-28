import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../domain/design/design.dart';
import 'tool_panels.dart';
import 'color_picker.dart';
import 'effects_section.dart';
import 'gradient_controls.dart';
import 'font_picker.dart';
import 'background_panel.dart';
import '../../../domain/design/transform.dart';

const palette = [
  0xFF222222, 0xFF757575, 0xFFFFFFFF, 0xFFE53935, 0xFFFB8C00, 0xFFFDD835,
  0xFF43A047, 0xFF00ACC1, 0xFF1E88E5, 0xFF8E24AA, 0xFFEC407A, 0xFFC9A227,
];

/// Propiedades del elemento seleccionado, según su tipo.
class PropertiesPanel extends StatelessWidget {
  const PropertiesPanel({
    super.key,
    required this.el,
    required this.revision,
    required this.patch,
    required this.newTag,
    required this.onCopy,
    required this.onDuplicate,
    required this.onDelete,
    required this.onCenter,
  });
  final El el;
  final int revision;
  final void Function(Map<String, dynamic> patch, [String? tag]) patch;
  final VoidCallback newTag, onCopy, onDuplicate, onDelete, onCenter;

  Widget _icon(IconData i, String tip, VoidCallback onTap) =>
      IconButton(icon: Icon(i), tooltip: tip, onPressed: onTap);

  Widget _slider(String label, double value, double min, double max,
          String shown, void Function(double) onChanged) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$label: $shown'),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          onChangeStart: (_) => newTag(),
          onChanged: onChanged,
        ),
      ]);

  Widget _field(String key, String label, String value,
          void Function(String) onChanged) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextFormField(
          key: ValueKey('$key${el.id}-$revision'),
          initialValue: value,
          maxLines: key == 'text' ? null : 1,
          decoration: InputDecoration(labelText: label, isDense: true),
          onChanged: onChanged,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final degrees =
        math.atan2(math.sin(el.rot), math.cos(el.rot)) * 180 / math.pi;
    final isText = el.type == 'text';
    return ListView(padding: const EdgeInsets.all(12), children: [
      panelTitle(context, isText ? 'Texto' : el.name),
      Wrap(children: [
        _icon(Icons.copy, 'Copiar', onCopy),
        _icon(Icons.control_point_duplicate, 'Duplicar', onDuplicate),
        _icon(el.hidden ? Icons.visibility_off : Icons.visibility,
            'Mostrar u ocultar', () => patch({'hidden': !el.hidden})),
        _icon(el.locked ? Icons.lock : Icons.lock_open, 'Bloquear',
            () => patch({'locked': !el.locked})),
        _icon(Icons.delete_outline, 'Eliminar', onDelete),
      ]),
      if (isText) ...[
        _field('text', 'Contenido', el.text,
            (v) => patch({'text': v}, 'text${el.id}')),
        _slider('Tamaño', el.fontSize, 2, 60,
            '${el.fontSize.toStringAsFixed(1)} mm',
            (v) => patch({'fontSize': v}, 'slider')),
        OutlinedButton.icon(
          icon: const Icon(Icons.font_download),
          label: Text('Fuente: ${el.font.isEmpty ? 'Sistema' : el.font}',
              style: TextStyle(fontFamily: el.font.isEmpty ? null : el.font)),
          onPressed: () async {
            final font = await pickFont(context, el.font);
            if (font != null) patch({'font': font});
          },
        ),
        const SizedBox(height: 8),
        _slider('Entre letras', el.letterSpacing, -0.5, 5,
            '${el.letterSpacing.toStringAsFixed(1)} mm',
            (v) => patch({'letterSpacing': v}, 'slider')),
        _slider(
            'Entre líneas',
            el.lineHeight == 0 ? 1.2 : el.lineHeight,
            0.8,
            2.5,
            el.lineHeight == 0 ? 'auto' : el.lineHeight.toStringAsFixed(2),
            (v) => patch({'lineHeight': v}, 'slider')),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (key, label, on) in [
            ('bold', 'Negrita', el.bold),
            ('italic', 'Cursiva', el.italic),
            ('underline', 'Subrayado', el.underline),
            ('strike', 'Tachado', el.strike),
            ('upper', 'MAYÚSCULAS', el.upper),
          ])
            FilterChip(
                label: Text(label),
                selected: on,
                onSelected: (v) => patch({key: v})),
          for (final (i, label) in ['Izq.', 'Centro', 'Der.'].indexed)
            ChoiceChip(
                label: Text(label),
                selected: el.align == i,
                onSelected: (_) => patch({'align': i})),
        ]),
      ],
      if (isText) EffectsSection(el: el, patch: patch, newTag: newTag),
      panelTitle(context, 'Apariencia'),
      if (el.type != 'image') ...[
        Wrap(children: [
          for (final c in palette)
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => patch({'color': c, 'color2': 0}),
              child: Container(
                width: 30,
                height: 30,
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(
                      width: el.color == c ? 3 : 1,
                      color: el.color == c
                          ? Theme.of(context).colorScheme.primary
                          : Colors.grey),
                ),
              ),
            ),
        ]),
        Wrap(spacing: 6, children: [
          OutlinedButton.icon(
              onPressed: () {
                newTag();
                showColorPicker(context,
                    color: el.color,
                    opacity: el.opacity,
                    onChanged: (c, a) =>
                        patch({'color': c, 'opacity': a}, 'slider'));
              },
              icon: const Icon(Icons.add),
              label: const Text('Color')),
          if (el.color2 != 0)
            OutlinedButton.icon(
                onPressed: () {
                  newTag();
                  showColorPicker(context,
                      color: el.color2,
                      onChanged: (c, _) => patch({'color2': c}, 'slider'));
                },
                icon: const Icon(Icons.add),
                label: const Text('Color final')),
        ]),
        const SizedBox(height: 8),
        _field(
            'hex',
            'Color HEX (ej. FF8800)',
            (el.color & 0xFFFFFF).toRadixString(16).padLeft(6, '0'), (v) {
          final n = int.tryParse(v.replaceAll('#', ''), radix: 16);
          if (v.replaceAll('#', '').length == 6 && n != null) {
            patch({'color': 0xFF000000 | n});
          }
        }),
      ],
      if (el.type != 'image' && el.type != 'text' && el.type != 'line')
        Wrap(children: [
          for (final (a, b) in gradients)
            swatch(a, b, () => patch({'color': a, 'color2': b})),
        ]),
      if (el.color2 != 0 && el.type != 'text' && el.type != 'image')
        GradientControls(
            el: el,
            onChange: (p, newStep) {
              if (newStep) newTag();
              if (p.isNotEmpty) patch(p, 'slider');
            }),
      if (el.type == 'image') ...[
        ImageOutlineSection(el: el, patch: patch, newTag: newTag),
        panelTitle(context, 'Marco'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (key, label) in const [
            ('', 'Ninguno'),
            ('ellipse', 'Círculo'),
            ('roundRect', 'Redondeado'),
            ('heart', 'Corazón'),
            ('star', 'Estrella'),
            ('hexagon', 'Hexágono'),
          ])
            ChoiceChip(
                label: Text(label),
                selected: el.mask == key,
                onSelected: (_) => patch({'mask': key})),
        ]),
        panelTitle(context, 'Recortar'),
        for (final (label, value, make) in [
          ('Izquierda', el.cropL, (double v) => cropped(el, l: v)),
          ('Derecha', el.cropR, (double v) => cropped(el, r: v)),
          ('Arriba', el.cropT, (double v) => cropped(el, t: v)),
          ('Abajo', el.cropB, (double v) => cropped(el, b: v)),
        ])
          _slider(label, value, 0, 0.45, '${(value * 100).round()} %', (v) {
            final n = make(v).toJson();
            patch({
              for (final k in ['cropL', 'cropT', 'cropR', 'cropB', 'w', 'h'])
                k: n[k]
            }, 'slider');
          }),
      ],
      _slider('Opacidad', el.opacity, 0, 1, '${(el.opacity * 100).round()} %',
          (v) => patch({'opacity': v}, 'slider')),
      if (!const ['text', 'image', 'line'].contains(el.type))
        _slider(
            'Contorno (0 = relleno)',
            el.stroke,
            0,
            10,
            '${el.stroke.toStringAsFixed(1)} mm',
            (v) => patch({'stroke': v}, 'slider')),
      if (el.type == 'line')
        _slider('Grosor', el.h, 0.3, 15, '${el.h.toStringAsFixed(1)} mm',
            (v) => patch({'h': v}, 'slider')),
      panelTitle(context, 'Posición'),
      Text('${el.w.toStringAsFixed(1)} × ${el.h.toStringAsFixed(1)} mm'),
      _slider('Rotación', degrees, -180, 180, '${degrees.round()}°',
          (v) => patch({'rot': v * math.pi / 180}, 'slider')),
      Wrap(children: [
        _icon(Icons.center_focus_strong, 'Centrar en la cara', onCenter),
        _icon(Icons.flip, 'Voltear horizontal',
            () => patch({'flipX': !el.flipX})),
        _icon(Icons.swap_vert, 'Voltear vertical',
            () => patch({'flipY': !el.flipY})),
      ]),
      _field('name', 'Nombre de capa', el.name,
          (v) => patch({'name': v}, 'name${el.id}')),
    ]);
  }
}
