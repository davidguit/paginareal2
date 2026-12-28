import 'package:flutter/material.dart';
import '../../../domain/design/design.dart';

/// Tipo y dirección del degradado, para figuras y fondos.
class GradientControls extends StatelessWidget {
  const GradientControls({super.key, required this.el, required this.onChange});
  final El el;
  final void Function(Map<String, dynamic>, bool newStep) onChange;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, children: [
          for (final (radial, label) in [(false, 'Lineal'), (true, 'Radial')])
            ChoiceChip(
                label: Text(label),
                selected: el.radial == radial,
                onSelected: (_) => onChange({'radial': radial}, true)),
        ]),
        if (!el.radial) ...[
          Text('Dirección: ${el.angle.round()}°'),
          Slider(
              value: el.angle.clamp(0, 360).toDouble(),
              max: 360,
              onChangeStart: (_) => onChange(const {}, true),
              onChanged: (v) => onChange({'angle': v}, false)),
        ],
      ]);
}
