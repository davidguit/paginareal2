import 'package:flutter/material.dart';
import '../../../domain/design/selection.dart';

/// Acciones para dos o más elementos.
class SelectionToolbar extends StatelessWidget {
  const SelectionToolbar({
    super.key,
    required this.count,
    required this.grouped,
    required this.onGroup,
    required this.onAlign,
    required this.onDistribute,
    required this.onDuplicate,
    required this.onDelete,
  });
  final int count;
  final bool grouped;
  final VoidCallback onGroup, onDuplicate, onDelete;
  final void Function(AlignTo) onAlign;
  final void Function(bool horizontal) onDistribute;

  @override
  Widget build(BuildContext context) {
    Widget item(IconData i, String tip, VoidCallback? onTap) =>
        IconButton(icon: Icon(i), tooltip: tip, onPressed: onTap);
    return Material(
      color: const Color(0xFFFFFFFF),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('$count elementos')),
          TextButton(
              onPressed: onGroup,
              child: Text(grouped ? 'Desagrupar' : 'Agrupar')),
          for (final (to, icon, tip) in const [
            (AlignTo.left, Icons.align_horizontal_left, 'Izquierda'),
            (AlignTo.centerX, Icons.align_horizontal_center, 'Centro'),
            (AlignTo.right, Icons.align_horizontal_right, 'Derecha'),
            (AlignTo.top, Icons.align_vertical_top, 'Arriba'),
            (AlignTo.centerY, Icons.align_vertical_center, 'Medio'),
            (AlignTo.bottom, Icons.align_vertical_bottom, 'Abajo'),
          ])
            item(icon, tip, () => onAlign(to)),
          item(Icons.horizontal_distribute, 'Distribuir en horizontal',
              count < 3 ? null : () => onDistribute(true)),
          item(Icons.vertical_distribute, 'Distribuir en vertical',
              count < 3 ? null : () => onDistribute(false)),
          item(Icons.control_point_duplicate, 'Duplicar', onDuplicate),
          item(Icons.delete_outline, 'Eliminar', onDelete),
        ]),
      ),
    );
  }
}
