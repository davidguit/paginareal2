import 'package:flutter/material.dart';
import '../core/units.dart';
import '../data/app_store.dart';
import '../data/project.dart';
import '../domain/box/box_geometry.dart';
import 'editor/editor_page.dart';
import 'export/viewer_page.dart';
import 'viewer3d/viewer_page.dart';
import 'bg_remove/bg_remove_page.dart';
import 'dialogs.dart';
import 'home_widgets.dart';
import 'builder/builder_page.dart';


/// Medidas orientativas (4.5 x 6.25 x 3.5 pulg). Verifica con tu figura.
final _builtIn = Project(
  id: 'builtin',
  name: 'Figura tipo Funko (orientativa)',
  width: 114.3,
  height: 158.75,
  depth: 88.9,
  updatedAt: DateTime(2026),
  isTemplate: true,
);

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store});
  final AppStore store;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  AppStore get store => widget.store;

  static const _tabs = [
    (Icons.home_outlined, 'Inicio'),
    (Icons.folder_outlined, 'Proyectos'),
    (Icons.dashboard_outlined, 'Plantillas'),
    (Icons.settings_outlined, 'Ajustes'),
  ];

  Future<void> _create([Project? base]) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => ProjectDialog(store: store, base: base));
    if (ok == true && mounted) setState(() => _tab = 1);
  }

  BoxNet? _netOf(Project p) {
    final spec = BoxSpec(width: p.width, height: p.height, depth: p.depth);
    return spec.validate() == null
        ? BoxNet.from(spec, store.loadParts(p))
        : null;
  }

  Widget _preview(Project p) => CustomPaint(
      size: const Size(double.infinity, 130),
      painter: NetPreview(_netOf(p), p.width, p.height, p.depth));

  /// 0 diseñador, 1 visor 3D, 2 PDF. Siempre sobre el proyecto elegido.
  Future<void> _go(int target) async {
    final list = [...store.projects.where((p) => !p.isTemplate)]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    var create = false;
    final p = await showModalBottomSheet<Project>(
      context: context,
      builder: (sheet) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16),
            children: [
          Text(list.isEmpty ? 'Aún no tienes proyectos' : 'Elige un proyecto',
              style: Theme.of(sheet).textTheme.titleLarge),
          for (final p in list)
            Card(
              child: ListTile(
                leading: SizedBox(width: 100, height: 56, child: _preview(p)),
                title: Text(p.name),
                onTap: () => Navigator.pop(sheet, p),
              ),
            ),
          if (list.isEmpty)
            FilledButton.icon(
                onPressed: () {
                  create = true;
                  Navigator.pop(sheet);
                },
                icon: const Icon(Icons.add),
                label: const Text('Crear proyecto')),
        ]),
      ),
    );
    if (!mounted) return;
    if (create) {
      await _create();
      return;
    }
    if (p == null) return;
    final net = _netOf(p);
    if (net == null) {
      // Medidas no válidas: el constructor muestra qué corregir.
      await Navigator.push(context,
          MaterialPageRoute<void>(
              builder: (_) => BuilderPage(store: store, project: p)));
      return;
    }
    final design = store.loadDesign(p.id);
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => switch (target) {
                  0 => EditorPage(store: store, project: p, net: net),
                  1 => Box3DPage(
                      net: net, design: design, parts: store.loadParts(p)),
                  _ => ViewerPage(
                      store: store, project: p, net: net, design: design),
                }));
  }

  Widget _tile(Project p, {bool builtIn = false}) {
    final u = store.unit;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Container(
            decoration: const BoxDecoration(
                gradient: LinearGradient(
                    colors: [Color(0xFFEDE6FF), Color(0xFFD9CCFF)])),
            child: _preview(p)),
        ListTile(
        contentPadding: const EdgeInsets.all(12),
        title: Text(p.name),
        subtitle: Text(
            '${u.format(p.width)} × ${u.format(p.height)} × ${u.format(p.depth)} ${u.name}'
            '${builtIn ? '' : '\n${p.updatedAt.day}/${p.updatedAt.month}/${p.updatedAt.year}'}'),
        onTap: p.isTemplate
    ? () => _create(p)
    : () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BuilderPage(store: store, project: p),
          ),
        );
      },
        trailing: builtIn
            ? null
            : PopupMenuButton<String>(
                onSelected: (a) async {
                  if (a == 'ren') {
                    final n = await askName(context, p.name);
                    if (n != null && n.isNotEmpty) await store.rename(p, n);
                  } else if (a == 'dup') {
                    await store.duplicate(p);
                  } else if (a == 'tpl') {
                    await store.saveAsTemplate(p);
                  } else {
                    await store.remove(p);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'ren', child: Text('Renombrar')),
                  if (!p.isTemplate) ...const [
                    PopupMenuItem(value: 'dup', child: Text('Duplicar')),
                    PopupMenuItem(value: 'tpl', child: Text('Crear plantilla')),
                  ],
                  const PopupMenuItem(value: 'del', child: Text('Eliminar')),
                ],
              ),
      ),
      ]),
    );
  }

  List<Widget> _content(BuildContext context) {
    final title = Theme.of(context).textTheme.titleLarge;
    final list = store.projects;
    switch (_tab) {
      case 0:
        return [
          HeroBanner(onCreate: _create),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            QuickCard(Icons.design_services, 'Diseñador 2D', 'Elige y diseña',
                const [Color(0xFFEDE4FF), Color(0xFFF9F6FF)], () => _go(0)),
            QuickCard(Icons.view_in_ar, 'Visor 3D', 'Gira y arma tu caja',
                const [Color(0xFFDDEBFF), Color(0xFFF5F9FF)], () => _go(1)),
            QuickCard(Icons.picture_as_pdf, 'Exportar PDF', 'Prepara la impresión',
                const [Color(0xFFFFE4F1), Color(0xFFFFF6FA)], () => _go(2)),
            QuickCard(Icons.auto_fix_high, 'Eliminar fondo', 'Con IA',
                const [Color(0xFFEDE4FF), Color(0xFFF9F6FF)],
                () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => const BgRemovePage()))),
            QuickCard(Icons.folder_special, 'Mis proyectos', 'Ver todos',
                const [Color(0xFFDFF6EE), Color(0xFFF5FCF9)],
                () => setState(() => _tab = 1)),
          ]),
          const SizedBox(height: 24),
          Text('Recientes', style: title),
          if (list.isEmpty) const Text('Aún no hay proyectos.'),
          for (final p in list.take(3)) _tile(p),
        ];
      case 1:
        return [
          Text('Proyectos guardados', style: title),
          if (list.isEmpty) const Text('Aún no hay proyectos.'),
          for (final p in list) _tile(p),
        ];
      case 2:
        return [
          Text('Plantillas', style: title),
          const Text('Toca una para crear un proyecto.'),
          _tile(_builtIn, builtIn: true),
          for (final p in store.templates) _tile(p),
        ];
      default:
        return [
          Text('Unidad de medida', style: title),
          const SizedBox(height: 12),
          SegmentedButton<Unit>(
            segments: [
              for (final u in Unit.values)
                ButtonSegment(value: u, label: Text(u.name))
            ],
            selected: {store.unit},
            onSelectionChanged: (s) => store.setUnit(s.first),
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    void go(int i) => setState(() => _tab = i);
    final body = ListenableBuilder(
      listenable: store,
      builder: (context, _) =>
          ListView(padding: const EdgeInsets.all(16), children: _content(context)),
    );
    return Scaffold(
      body: SafeArea(
        child: wide
            ? Row(children: [
                SideMenu(tabs: _tabs, selected: _tab, onSelected: go),
                Expanded(child: body),
              ])
            : body,
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: go,
              destinations: [
                for (final t in _tabs)
                  NavigationDestination(icon: Icon(t.$1), label: t.$2)
              ],
            ),
    );
  }
}
