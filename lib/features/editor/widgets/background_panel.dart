import 'package:flutter/material.dart';
import '../../../domain/design/design.dart';
import 'gradient_controls.dart';
import 'properties_panel.dart';
import 'tool_panels.dart';

const gradients = [
  (0xFFFF8A65, 0xFFEC407A),
  (0xFF42A5F5, 0xFF7E57C2),
  (0xFF26C6DA, 0xFF66BB6A),
  (0xFFFFE082, 0xFFC9A227),
  (0xFF434343, 0xFF000000),
  (0xFFFFFFFF, 0xFFB0BEC5),
];

Widget swatch(int color, int color2, VoidCallback onTap) => InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.grey),
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(color), Color(color2 == 0 ? color : color2)]),
        ),
      ),
    );

class BackgroundPanel extends StatelessWidget {
  const BackgroundPanel({
    super.key,
    required this.onPick,
    required this.current,
    required this.onStyle,
    required this.onCustom,
    required this.onClear,
    required this.onAll,
  });
  final void Function(int color, int color2) onPick;
  final VoidCallback onClear, onCustom;
  final El? current;
  final void Function(Map<String, dynamic>, bool) onStyle;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(12), children: [
        panelTitle(context, 'Color de fondo'),
        Wrap(children: [
          for (final c in palette) swatch(c, 0, () => onPick(c, 0))
        ]),
        OutlinedButton.icon(
            onPressed: onCustom,
            icon: const Icon(Icons.add),
            label: const Text('Color personalizado')),
        panelTitle(context, 'Degradados'),
        Wrap(children: [
          for (final (a, b) in gradients) swatch(a, b, () => onPick(a, b))
        ]),
        if (current != null && current!.color2 != 0)
          GradientControls(el: current!, onChange: onStyle),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onClear, child: const Text('Quitar fondo')),
        const SizedBox(height: 8),
        FilledButton(
            onPressed: onAll, child: const Text('Aplicar a todas las caras')),
      ]);
}
