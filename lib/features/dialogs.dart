import 'package:flutter/material.dart';
import '../core/units.dart';
import '../data/app_store.dart';
import '../data/project.dart';

/// Crea un proyecto; si recibe [base], copia sus medidas.
class ProjectDialog extends StatefulWidget {
  const ProjectDialog({super.key, required this.store, this.base});
  final AppStore store;
  final Project? base;
  @override
  State<ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends State<ProjectDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.base?.name ?? '');
  late final _dims = [
    for (final v in [widget.base?.width, widget.base?.height, widget.base?.depth])
      TextEditingController(text: v == null ? '' : widget.store.unit.format(v))
  ];

  @override
  void dispose() {
    _name.dispose();
    for (final c in _dims) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final u = widget.store.unit;
    final mm = [for (final c in _dims) u.toMm(parseMeasure(c.text)!)];
    final id = widget.store.newId();
    if (widget.base != null) widget.store.copyDesign(widget.base!.id, id);
    widget.store.add(Project(
      id: id,
      name: _name.text.trim(),
      width: mm[0],
      height: mm[1],
      depth: mm[2],
      updatedAt: DateTime.now(),
    ));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Ancho', 'Alto', 'Profundidad'];
    return AlertDialog(
      title: const Text('Nuevo proyecto'),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nombre'),
            validator: (t) => (t ?? '').trim().isEmpty ? 'Requerido' : null,
          ),
          for (var i = 0; i < 3; i++)
            TextFormField(
              controller: _dims[i],
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                  labelText: labels[i], suffixText: widget.store.unit.name),
              validator: (t) =>
                  parseMeasure(t ?? '') == null ? 'Mayor que 0' : null,
            ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: const Text('Crear')),
      ],
    );
  }
}

Future<String?> askName(BuildContext context, String current) {
  var value = current;
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Renombrar'),
      content: TextFormField(
          initialValue: current, autofocus: true, onChanged: (v) => value = v),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(c, value.trim()),
            child: const Text('Guardar')),
      ],
    ),
  );
}
