import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/units.dart';
import '../../../domain/design/design.dart';

/// Acciones rápidas del elemento seleccionado.
class ContextToolbar extends StatelessWidget {
  const ContextToolbar({
    super.key,
    required this.el,
    required this.keepRatio,
    required this.patch,
    required this.onKeepRatio,
    required this.onDuplicate,
    required this.onDelete,
    required this.onCopy,
    required this.onPaste,
    required this.onOrder,
    required this.onEditText,
    required this.onColor,
  });
  final El el;
  final bool keepRatio;
  final void Function(Map<String, dynamic>) patch;
  final VoidCallback onKeepRatio, onDuplicate, onDelete, onCopy, onEditText;
  final VoidCallback onColor;
  final VoidCallback? onPaste;
  final void Function(int step) onOrder;

  Future<String?> _ask(BuildContext context, String label, double value) {
    var text = value.toStringAsFixed(1);
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        content: TextFormField(
            initialValue: text,
            autofocus: true,
            decoration: InputDecoration(labelText: label),
            onChanged: (v) => text = v),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, text),
              child: const Text('Aplicar')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget item(IconData i, String tip, VoidCallback? onTap,
            [bool on = false]) =>
        IconButton(
            icon: Icon(i),
            tooltip: tip,
            onPressed: onTap,
            isSelected: on,
            color: on ? Theme.of(context).colorScheme.primary : null);
    final free = !el.locked;
    return Material(
      color: const Color(0xFFFFFFFF),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          if (el.type == 'text' && free) ...[
            item(Icons.edit, 'Editar texto', onEditText),
            item(Icons.format_bold, 'Negrita',
                () => patch({'bold': !el.bold}), el.bold),
            item(Icons.format_italic, 'Cursiva',
                () => patch({'italic': !el.italic}), el.italic),
            item(
                [
                  Icons.format_align_left,
                  Icons.format_align_center,
                  Icons.format_align_right
                ][el.align],
                'Alineación',
                () => patch({'align': (el.align + 1) % 3})),
          ],
          if (el.type != 'image' && free)
            IconButton(
                icon: Icon(Icons.circle, color: Color(el.color)),
                tooltip: 'Color',
                onPressed: onColor),
          if (free) ...[
            item(Icons.straighten, 'Ancho exacto', () async {
              final v = parseMeasure(
                  await _ask(context, 'Ancho (mm)', el.w) ?? '');
              if (v == null) return;
              patch({
                'w': v,
                if (el.type == 'image' && keepRatio) 'h': el.h * v / el.w
              });
            }),
            item(Icons.rotate_right, 'Ángulo exacto', () async {
              final t = await _ask(context, 'Ángulo en grados',
                  el.rot * 180 / math.pi);
              final v = double.tryParse((t ?? '').replaceAll(',', '.'));
              if (v != null && v.isFinite) {
                patch({'rot': v * math.pi / 180});
              }
            }),
            item(keepRatio ? Icons.link : Icons.link_off,
                'Mantener proporciones', onKeepRatio, keepRatio),
          ],
          item(Icons.control_point_duplicate, 'Duplicar', onDuplicate),
          item(Icons.copy, 'Copiar', onCopy),
          item(Icons.paste, 'Pegar', onPaste),
          item(Icons.flip_to_front, 'Subir una capa', () => onOrder(1)),
          item(Icons.flip_to_back, 'Bajar una capa', () => onOrder(-1)),
          item(el.locked ? Icons.lock : Icons.lock_open, 'Bloquear',
              () => patch({'locked': !el.locked}), el.locked),
          item(el.hidden ? Icons.visibility_off : Icons.visibility,
              'Ocultar o mostrar', () => patch({'hidden': !el.hidden})),
          item(Icons.delete_outline, 'Eliminar', onDelete),
        ]),
      ),
    );
  }
}
