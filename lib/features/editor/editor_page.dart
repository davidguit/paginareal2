import '../bg_remove/bg_remove_page.dart';
import '../viewer3d/viewer_page.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/app_store.dart';
import '../../data/asset_store.dart';
import '../../data/project.dart';
import '../../domain/box/box_geometry.dart';
import '../../domain/box/separate_faces.dart';
import '../../domain/design/design.dart';
import '../../domain/design/transform.dart';
import '../../domain/design/selection.dart';
import 'face_painter.dart';
import 'widgets/editor_shortcuts.dart';
import 'import_flow.dart';
import 'widgets/color_picker.dart';
import '../../domain/design/arrange.dart';
import '../export/viewer_page.dart';
import 'text_layout.dart';
import 'widgets/context_toolbar.dart';
import 'widgets/background_panel.dart';
import 'widgets/selection_toolbar.dart';
import 'widgets/properties_panel.dart';
import 'widgets/tool_panels.dart';

class EditorPage extends StatefulWidget {
  const EditorPage(
      {super.key, required this.store, required this.project, required this.net});
  final AppStore store;
  final Project project;
  final BoxNet net;
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final History<Design> _h =
      History(widget.store.loadDesign(widget.project.id));
  final _assets = AssetStore();
  final _images = <String, ui.Image>{};
  PanelId _face = PanelId.front;
  String? _sel;
  String? _editing, _lastTap; // edición directa y doble toque
  DateTime _lastTapAt = DateTime(0);
  String? _pinned; // selección vigente al abrir un panel
  bool _saving = false, _picking = false;
  static List<El> _clipboard = []; // sirve entre caras y proyectos
  final _focus = FocusNode();
  String _tool = 'shapes';
  bool _grid = false, _snap = true, _keepRatio = true;
  double? _gx, _gy;
  String? _badge;
  Set<String> _multi = {};
  bool _selectMode = false;
  List<El> _from = const []; // selección al comenzar el gesto
  Offset _anchorMm = Offset.zero;
  Rect? _marquee;
  El? _e0; // estado al comenzar el gesto
  (int, int) _handle = (1, 1);
  double _zoom = 1, _startZoom = 1, _k = 1;
  Offset _pan = Offset.zero, _origin = Offset.zero, _down = Offset.zero;
  Offset _grab = Offset.zero;
  String _mode = 'pan';
  int _gesture = 0, _seq = 0, _rev = 0;
  Timer? _timer;

  Panel get _panel => widget.net.panel(_face);
  List<El> get _items => _h.value[_face.name] ?? const [];
  El? get _el => _items.where((e) => e.id == _sel).firstOrNull;
  String _newId() => '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  @override
  void initState() {
    super.initState();
    for (final list in _h.value.values) {
      for (final e in list) {
        if (e.asset != null) _load(e.asset!);
      }
    }
  }

  @override
  void dispose() {
    _save();
    _focus.dispose();
    for (final i in _images.values) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _load(String name) async {
    if (_images.containsKey(name)) return;
    final img = await _assets.load(name);
    if (img != null && mounted) setState(() => _images[name] = img);
  }

  Future<void> _save() {
    _timer?.cancel();
    return widget.store.saveDesign(widget.project.id, _h.value);
  }

  void _changed(VoidCallback change) {
    setState(() {
      change();
      _saving = true;
    });
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), () async {
      await _save();
      if (mounted) setState(() => _saving = false);
    });
  }

  /// Deshacer/rehacer también refresca los campos de texto.
  void _step(VoidCallback f) => _changed(() {
        f();
        _editing = null;
        _rev++;
      });

  void _set(List<El> list, [String? tag]) =>
      _changed(() => _h.apply({..._h.value, _face.name: list}, tag));

  static const _metrics = {
    'text', 'fontSize', 'font', 'bold', 'italic', 'letterSpacing',
    'lineHeight', 'w',
  };

  /// El alto de un cuadro de texto se ajusta a su contenido.
  El _fit(El e) => e.type == 'text' ? e.copy({'h': textHeightMm(e)}) : e;

  void _patch(Map<String, dynamic> patch, [String? tag]) => _set([
        for (final e in _items)
          if (e.id != _sel)
            e
          else if (patch.keys.any(_metrics.contains))
            _fit(e.copy(patch))
          else
            e.copy(patch)
      ], tag);

  bool get _isEditing => _items.any((e) => e.id == _editing);

  void _finishEdit() => setState(() {
        _editing = null;
        _rev++;
      });

  void _tap(Offset mm) {
    final e = _hit(mm);
    if (_isEditing) _finishEdit();
    if (_adding) {
      final unit = e == null ? <String>{} : _unit(e);
      _select(e == null
          ? {}
          : _ids.containsAll(unit)
              ? _ids.difference(unit)
              : {..._ids, ...unit});
      return;
    }
    // Doble toque en un grupo: entra y selecciona solo ese elemento.
    if (e != null && e.group.isNotEmpty && _sel != e.id) {
      final now = DateTime.now();
      final twice = e.id == _lastTap &&
          now.difference(_lastTapAt).inMilliseconds < 400;
      _lastTap = e.id;
      _lastTapAt = now;
      _select(twice ? {e.id} : _unit(e));
      return;
    }
    _multi = {};
    final now = DateTime.now();
    final twice = e != null &&
        e.id == _lastTap &&
        now.difference(_lastTapAt).inMilliseconds < 400;
    _lastTap = e?.id;
    _lastTapAt = now;
    setState(() {
      _sel = e?.id;
      _pinned = null;
      if (twice && e.type == 'text' && !e.locked) _editing = e.id;
    });
  }

  void _add(El e) {
    final added = e.copy({'group': ''});
    _set([..._items, added]);
    _select({added.id});
  }

  void _create(String type,
      {double? w,
      double? h,
      String? asset,
      String text = 'Tu texto',
      double scale = 1,
      bool bold = false}) {
    final side = math.min(_panel.width, _panel.height) * 0.5;
    _add(_fit(El(
      id: _newId(),
      type: type,
      x: _panel.width / 2,
      y: _panel.height / 2,
      w: w ?? side,
      h: h ?? side,
      color: type == 'text' ? 0xFF222222 : 0xFF1E88E5,
      text: type == 'text' ? text : '',
      bold: bold,
      fontSize: math.max(3, side / 6 * scale),
      asset: asset,
      name: shapes[type]?.$1 ?? (type == 'text' ? 'Texto' : 'Imagen'),
    )));
  }

  /// Ignora toques repetidos mientras la galería está abierta.
  Future<void> _pickImage() async {
    if (_picking) return;
    _picking = true;
    try {
      await _importImage();
    } catch (error) {
      debugPrint('No se pudo importar la imagen: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo abrir la imagen.')));
      }
    } finally {
      _picking = false;
    }
  }

  Future<void> _importImage() async {
    final messenger = ScaffoldMessenger.of(context);
    final face = _face;
    final name = await _assets.pick();
    if (name == null) return;
    await _load(name);
    final img = _images[name];
    if (!mounted || face != _face) return;
    if (img == null) {
      messenger.showSnackBar(
          const SnackBar(content: Text('No se pudo leer la imagen.')));
      return;
    }
    final w = _panel.width * 0.8;
    _create('image', w: w, h: w * img.height / img.width, asset: name);
  }

  Future<void> _cutout() async {
    final face = _face;
    final png = await Navigator.push<Uint8List>(context,
        MaterialPageRoute(builder: (_) => const BgRemovePage(canInsert: true)));
    if (png == null || !mounted || face != _face) return;
    final name = await _assets.saveBytes(png, 'png');
    await _load(name);
    final img = _images[name];
    if (img == null || !mounted || face != _face) return;
    final w = _panel.width * 0.8;
    _create('image', w: w, h: w * img.height / img.width, asset: name);
  }

  Future<void> _import() async {
    if (_picking) return;
    _picking = true;
    final face = _face;
    try {
      final result = await importFile(context, _panel.width);
      if (result != null && mounted && face == _face) {
        await _load(result.asset);
        final img = _images[result.asset];
        if (img != null && mounted) {
          _create('image',
              w: result.widthMm,
              h: result.widthMm * img.height / img.width,
              asset: result.asset);
        }
      }
      if (mounted) setState(() {}); // refresca la lista de fuentes
    } catch (error) {
      debugPrint('No se pudo importar: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('No se pudo importar: $error')));
      }
    } finally {
      _picking = false;
    }
  }

  Offset _toMm(Offset p) => (p - _origin) / _k;

  Offset _rotate(Offset v, double a) => Offset(
      v.dx * math.cos(a) - v.dy * math.sin(a),
      v.dx * math.sin(a) + v.dy * math.cos(a));

  El? _hit(Offset mm) {
    for (final e in _items.reversed) {
      final v = _rotate(mm - Offset(e.x, e.y), -e.rot);
      if (!e.hidden &&
          v.dx.abs() <= e.w / 2 + 6 / _k &&
          v.dy.abs() <= e.h / 2 + 6 / _k) {
        return e;
      }
    }
    return null;
  }

  List<El> get _picked =>
      _items.where((e) => _multi.contains(e.id) && !e.hidden).toList();

  Set<String> _unit(El e) => e.group.isEmpty
      ? {e.id}
      : {for (final x in _items) if (x.group == e.group) x.id};

  void _select(Set<String> ids) => setState(() {
        _sel = ids.length == 1 ? ids.first : null;
        _multi = ids.length > 1 ? ids : {};
        _pinned = null;
      });

  bool get _adding => _selectMode || HardwareKeyboard.instance.isShiftPressed;

  Set<String> get _ids => _multi.isNotEmpty ? _multi : {if (_sel != null) _sel!};

  static Rect _rect(Bounds b) => Rect.fromLTRB(b.l, b.t, b.r, b.b);

  void _replace(List<El> changed, [String? tag]) {
    final map = {for (final e in changed) e.id: e};
    _set([for (final e in _items) map[e.id] ?? e], tag);
  }

  List<El> get _movable => _picked.where((e) => !e.locked).toList();

  void _beginGroup(String mode, Offset m) {
    _mode = mode;
    _from = _movable;
    _grab = m;
  }

  void _updateGroup(Offset m, String tag) {
    if (_from.isEmpty) return;
    final b = boundsOf(_from);
    if (_mode == 'grot') {
      final c = Offset((b.l + b.r) / 2, (b.t + b.b) / 2);
      var a = (m - c).direction - (_grab - c).direction;
      final snap = (a / (math.pi / 4)).round() * math.pi / 4;
      if (_snap && (a - snap).abs() < 0.06) a = snap;
      _badge = '${(math.atan2(math.sin(a), math.cos(a)) * 180 / math.pi).round()}°';
      _replace(rotateItems(_from, (x: c.dx, y: c.dy), a), tag);
      return;
    }
    if (_mode == 'gsize') {
      final base = (_grab - _anchorMm).distance;
      if (base == 0) return;
      final f = math.max(0.1, (m - _anchorMm).distance / base);
      final scaled =
          scaleItems(_from, (x: _anchorMm.dx, y: _anchorMm.dy), f);
      _replace([for (final e in scaled) _fit(e)], tag);
      return;
    }
    var to = Offset((b.l + b.r) / 2, (b.t + b.b) / 2) + (m - _grab);
    _gx = _gy = null;
    if (_snap) {
      final r = snapMove(
          moving: El(
              id: '', type: 'rect', x: 0, y: 0, w: b.r - b.l, h: b.b - b.t),
          to: (x: to.dx, y: to.dy),
          others: _items.where((e) => !_multi.contains(e.id) && !e.hidden),
          width: _panel.width,
          height: _panel.height,
          threshold: 6 / _k,
          grid: _grid);
      to = Offset(r.x, r.y);
      _gx = r.gx;
      _gy = r.gy;
    }
    final d = to - Offset((b.l + b.r) / 2, (b.t + b.b) / 2);
    _replace(
        [for (final e in _from) e.copy({'x': e.x + d.dx, 'y': e.y + d.dy})],
        tag);
  }

  Widget _selectionBar() {
    final items = _picked;
    final grouped = items.isNotEmpty &&
        items.first.group.isNotEmpty &&
        items.every((e) => e.group == items.first.group);
    return SelectionToolbar(
      count: items.length,
      grouped: grouped,
      onGroup: () {
        final id = grouped ? '' : _newId();
        _replace([for (final e in items) e.copy({'group': id})]);
      },
      onAlign: (to) => _replace(alignItems(_movable, to)),
      onDistribute: (h) =>
          _replace(distributeItems(_movable, horizontal: h)),
      onDuplicate: () {
        final groups = <String, String>{};
        final copies = [
          for (final e in items)
            e.copy({
              'id': _newId(),
              'x': e.x + 4,
              'y': e.y + 4,
              'locked': false,
              'group': e.group.isEmpty
                  ? ''
                  : groups.putIfAbsent(e.group, _newId),
            })
        ];
        _set([..._items, ...copies]);
        _select({for (final e in copies) e.id});
      },
      onDelete: () {
        _set([..._items.where((e) => !_multi.contains(e.id) || e.locked)]);
        _select({});
      },
    );
  }

  List<El> get _chosen => _items.where((e) => _ids.contains(e.id)).toList();

  void _copy() {
    if (_chosen.isNotEmpty) setState(() => _clipboard = _chosen);
  }

  void _insert(List<El> source) {
    if (source.isEmpty) return;
    final copies = cloneItems(source, _newId);
    _set([..._items, ...copies]);
    _select({for (final e in copies) e.id});
  }

  void _delete() {
    final ids = {for (final e in _chosen) if (!e.locked) e.id};
    if (ids.isEmpty) return;
    _set([..._items.where((e) => !ids.contains(e.id))]);
    _select(_ids.difference(ids));
  }

  void _cut() {
    _copy();
    _delete();
  }

  void _group(bool on) {
    if (_chosen.length < 2) return;
    final id = on ? _newId() : '';
    _replace([for (final e in _chosen) e.copy({'group': id})]);
  }

  void _order(Order o) => _set(reorder(_items, _ids, o));

  void _center({required bool horizontal}) {
    final items = _chosen.where((e) => !e.locked).toList();
    if (items.isEmpty) return;
    final b = boundsOf(items);
    final dx = horizontal ? (_panel.width - b.l - b.r) / 2 : 0.0;
    final dy = horizontal ? 0.0 : (_panel.height - b.t - b.b) / 2;
    _replace(
        [for (final e in items) e.copy({'x': e.x + dx, 'y': e.y + dy})]);
  }

  /// Menú Organizar: clic derecho o pulsación larga.
  Future<void> _menu(Offset global, Offset local) async {
    final hit = _hit(_toMm(local));
    if (hit != null && !_ids.contains(hit.id)) _select(_unit(hit));
    final some = _chosen.isNotEmpty, many = _chosen.length > 1;
    void lock(bool v) =>
        _replace([for (final e in _chosen) e.copy({'locked': v})]);
    final options = <(String, bool, VoidCallback)>[
      ('Copiar', some, _copy),
      ('Cortar', some, _cut),
      ('Pegar', _clipboard.isNotEmpty, () => _insert(_clipboard)),
      ('Duplicar', some, () => _insert(_chosen)),
      ('Eliminar', some, _delete),
      ('Traer al frente', some, () => _order(Order.front)),
      ('Adelantar una posición', some, () => _order(Order.forward)),
      ('Retroceder una posición', some, () => _order(Order.backward)),
      ('Enviar al fondo', some, () => _order(Order.back)),
      ('Centrar horizontalmente', some, () => _center(horizontal: true)),
      ('Centrar verticalmente', some, () => _center(horizontal: false)),
      ('Agrupar', many, () => _group(true)),
      ('Desagrupar', many, () => _group(false)),
      ('Bloquear', some, () => lock(true)),
      ('Desbloquear', some, () => lock(false)),
      ('Ocultar', some,
          () => _replace(
              [for (final e in _chosen) e.copy({'hidden': true})])),
      ('Mostrar todo', _items.any((e) => e.hidden),
          () => _replace(
              [for (final e in _items) e.copy({'hidden': false})])),
    ];
    final size = MediaQuery.sizeOf(context);
    final picked = await showMenu<VoidCallback>(
      context: context,
      position: RelativeRect.fromLTRB(global.dx, global.dy,
          size.width - global.dx, size.height - global.dy),
      items: [
        for (final (label, enabled, action) in options)
          PopupMenuItem(value: action, enabled: enabled, child: Text(label)),
      ],
    );
    if (mounted) picked?.call();
  }

  Map<ShortcutActivator, VoidCallback> get _shortcuts => {
        for (final meta in [false, true])
          for (final (key, shift, action) in <(LogicalKeyboardKey, bool,
              VoidCallback)>[
            (LogicalKeyboardKey.keyC, false, _copy),
            (LogicalKeyboardKey.keyX, false, _cut),
            (LogicalKeyboardKey.keyV, false, () => _insert(_clipboard)),
            (LogicalKeyboardKey.keyD, false, () => _insert(_chosen)),
            (LogicalKeyboardKey.keyZ, false, () => _step(_h.undo)),
            (LogicalKeyboardKey.keyY, false, () => _step(_h.redo)),
            (
              LogicalKeyboardKey.keyA,
              false,
              () => _select({
                    for (final e in _items)
                      if (!e.hidden && !e.locked) e.id
                  })
            ),
            (LogicalKeyboardKey.keyG, false, () => _group(true)),
            (LogicalKeyboardKey.keyG, true, () => _group(false)),
          ])
            SingleActivator(key,
                control: !meta, meta: meta, shift: shift): action,
        const SingleActivator(LogicalKeyboardKey.delete): _delete,
        const SingleActivator(LogicalKeyboardKey.backspace): _delete,
      };

  void _start(ScaleStartDetails d) {
    if (_isEditing) _finishEdit();
    _startZoom = _zoom;
    _gesture++;
    final m = _toMm(_down);
    var e = _el;
    _mode = 'pan';
    if (d.pointerCount > 1) return;
    if (_picked.length > 1) {
      final r = _rect(boundsOf(_picked));
      final corners = [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight];
      final knob = r.topCenter - Offset(0, 32 / _k);
      if ((m - knob).distance < 24 / _k && _movable.isNotEmpty) {
        _beginGroup('grot', m);
        return;
      }
      for (var i = 0; i < 4; i++) {
        if ((m - corners[i]).distance < 24 / _k && _movable.isNotEmpty) {
          _anchorMm = corners[3 - i];
          _beginGroup('gsize', m);
          return;
        }
      }
      if (!_adding && r.contains(m)) {
        _beginGroup('gmove', m);
        return;
      }
    }
    if (e != null && !e.locked && !e.hidden) {
      final c = Offset(e.x, e.y);
      final knob = c + _rotate(Offset(0, -e.h / 2 - 32 / _k), e.rot);
      if ((m - knob).distance < 24 / _k) {
        _mode = 'rotate';
        _e0 = e;
        return;
      }
      // El control más cercano, salvo que el dedo esté más cerca del centro.
      var best = math.min(24 / _k, (m - c).distance);
      for (final (hx, hy) in handlesFor(e, _keepRatio)) {
        final p = c + _rotate(Offset(hx * e.w / 2, hy * e.h / 2), e.rot);
        if ((m - p).distance < best) {
          best = (m - p).distance;
          _handle = (hx, hy);
          _mode = 'size';
        }
      }
      if (_mode == 'size') {
        _e0 = e;
        return;
      }
    }
    e = _hit(m);
    if (e == null && _adding) {
      _mode = 'box';
      _grab = m;
      return;
    }
    if (e == null) {
      _select({});
    } else {
      if (_adding || _sel != e.id) {
        _select({
          if (_adding || _ids.contains(e.id)) ..._ids,
          ..._unit(e),
        });
      }
      if (_multi.isNotEmpty) {
        _beginGroup('gmove', m);
        return;
      }
    }
    _mode = e == null || e.locked ? 'pan' : 'move';
    if (e != null) _grab = Offset(e.x, e.y) - m;
  }

  void _update(ScaleUpdateDetails d) {
    if (d.pointerCount > 1 || _mode == 'pan') {
      setState(() {
        _zoom = (_startZoom * d.scale).clamp(0.3, 8).toDouble();
        _pan += d.focalPointDelta;
      });
      return;
    }
    final m = _toMm(d.localFocalPoint);
    final tag = 'g$_gesture';
    if (_mode == 'box') {
      setState(() => _marquee = Rect.fromPoints(_grab, m));
      return;
    }
    if (_mode == 'gmove' || _mode == 'gsize' || _mode == 'grot') {
      _updateGroup(m, tag);
      return;
    }
    final e = _el;
    if (e == null) return;
    if (_mode == 'move') {
      var p = m + _grab;
      _gx = _gy = null;
      if (_snap) {
        final r = snapMove(
            moving: e,
            to: (x: p.dx, y: p.dy),
            others: _items.where((o) => o.id != e.id && !o.hidden),
            width: _panel.width,
            height: _panel.height,
            threshold: 6 / _k,
            grid: _grid);
        p = Offset(r.x, r.y);
        _gx = r.gx;
        _gy = r.gy;
      }
      _patch({'x': p.dx, 'y': p.dy}, tag);
    } else if (_mode == 'size') {
      _resize(_e0!, (x: m.dx, y: m.dy), tag);
    } else {
      final v = m - Offset(e.x, e.y);
      var a = math.atan2(v.dy, v.dx) + math.pi / 2;
      a = math.atan2(math.sin(a), math.cos(a));
      final snap = (a / (math.pi / 4)).round() * math.pi / 4;
      if (_snap && (a - snap).abs() < 0.06) a = snap;
      _badge = '${(a * 180 / math.pi).round()}°';
      _patch({'rot': a}, tag);
    }
  }

  void _resize(El e0, Pt pointer, String tag) {
    final (hx, hy) = _handle;
    final text = e0.type == 'text';
    final corner = hx != 0 && hy != 0;
    final size = resizedSize(
        e0, hx, hy, pointer, corner && (text || _keepRatio));
    var n = e0.copy({'w': size.w, 'h': size.h});
    // En texto, las esquinas escalan la letra; los lados cambian el ancho.
    if (text && corner) {
      final s = size.w / e0.w;
      n = n.copy({
        'fontSize': e0.fontSize * s,
        'letterSpacing': e0.letterSpacing * s,
      });
    }
    n = _fit(n);
    final c =
        centerFrom(anchorOf(e0, hx, hy), hx, hy, n.w, n.h, e0.rot);
    n = n.copy({'x': c.x, 'y': c.y});
    _badge = '${n.w.toStringAsFixed(1)} × ${n.h.toStringAsFixed(1)} mm';
    _set([for (final x in _items) x.id == n.id ? n : x], tag);
  }

  void _wheel(PointerSignalEvent event, Size view) {
    if (event is! PointerScrollEvent) return;
    final next =
        (_zoom * (event.scrollDelta.dy < 0 ? 1.1 : 1 / 1.1)).clamp(0.3, 8);
    final f = next / _zoom;
    final at = event.localPosition - view.center(Offset.zero);
    setState(() {
      _pan = at - (at - _pan) * f;
      _zoom = next.toDouble();
    });
  }

  void _pickColor(El e) {
    final tag = 'c${_gesture++}';
    showColorPicker(context,
        color: e.color,
        opacity: e.opacity,
        onChanged: (c, a) =>
            _patch({'color': c, 'color2': 0, 'opacity': a}, tag));
  }

  void _customBackground() {
    final tag = 'c${_gesture++}';
    showColorPicker(context,
        color: _background?.color ?? 0xFFFFFFFF,
        onChanged: (c, _) => _changed(() => _h.apply({
              ..._h.value,
              _bgKey: [
                El(id: 'bg', type: 'rect', x: 0, y: 0, w: 1, h: 1, color: c)
              ]
            }, tag)));
  }

  void _styleBackground(Map<String, dynamic> patch, bool newStep) {
    if (newStep) _gesture++;
    final bg = _background;
    if (bg == null || patch.isEmpty) return;
    _changed(() => _h.apply({
          ..._h.value,
          _bgKey: [bg.copy(patch)]
        }, 'bg$_gesture'));
  }

  Widget _toolbar(El e) => ContextToolbar(
        onColor: () => _pickColor(e),
        el: e,
        keepRatio: _keepRatio,
        patch: _patch,
        onKeepRatio: () => setState(() => _keepRatio = !_keepRatio),
        onDuplicate: () =>
            _add(e.copy({'id': _newId(), 'x': e.x + 4, 'y': e.y + 4})),
        onDelete: () => _set([..._items]..removeWhere((x) => x.id == e.id)),
        onCopy: _copy,
        onPaste: _clipboard.isEmpty ? null : () => _insert(_clipboard),
        onOrder: (step) => _move(_items.indexWhere((x) => x.id == e.id), step),
        onEditText: () => setState(() => _editing = e.id),
      );

  Widget _canvas() => LayoutBuilder(builder: (context, box) {
        final p = _panel;
        final fit = math.max(
            0.1,
            math.min((box.maxWidth - 90) / p.width,
                (box.maxHeight - 90) / p.height));
        _k = fit * _zoom;
        _origin = Offset((box.maxWidth - p.width * _k) / 2,
                (box.maxHeight - p.height * _k) / 2) +
            _pan;
        final editing = _items.where((e) => e.id == _editing).firstOrNull;
        final listener = Listener(
          onPointerDown: (e) {
            _down = e.localPosition;
            if (!_isEditing) _focus.requestFocus();
          },
          onPointerSignal: (e) => _wheel(e, box.biggest),
          child: GestureDetector(
            onTapUp: (d) => _tap(_toMm(d.localPosition)),
            onSecondaryTapUp: (d) => _menu(d.globalPosition, d.localPosition),
            onLongPressStart: (d) => _menu(d.globalPosition, d.localPosition),
            onScaleStart: _start,
            onScaleUpdate: _update,
            onScaleEnd: (_) => setState(() {
              final area = _marquee;
              if (area != null) {
                _select({
                  ..._ids,
                  for (final e in _items)
                    if (!e.hidden && area.overlaps(_rect(boundsOf([e]))))
                      ..._unit(e),
                });
                _marquee = null;
              }
              _gx = _gy = null;
              _badge = null;
            }),
            child: ColoredBox(
              color: const Color(0xFFE9EAEE),
              child: CustomPaint(
                size: Size.infinite,
                painter: FacePainter(
                    panel: p, items: [..._items.where((e) => e.id != editing?.id)],
                    images: _images, origin: _origin,
                    k: _k, selected: editing == null ? _el : null, grid: _grid, guideX: _gx, guideY: _gy, keepRatio: _keepRatio, badge: _badge,
                    marked: [for (final e in _picked) _rect(boundsOf([e]))],
                    groupBox: _picked.length > 1
                        ? _rect(boundsOf(_picked))
                        : null,
                    marquee: _marquee,
                    background: _background),
              ),
            ),
          ),
        );
        return Stack(children: [
          Positioned.fill(child: listener),
          if (editing != null)
            Positioned(
              left: _origin.dx + (editing.x - editing.w / 2) * _k,
              top: _origin.dy + (editing.y - editing.h / 2) * _k,
              width: math.max(editing.w * _k, 80),
              child: TextFormField(
                key: ValueKey('inline${editing.id}'),
                initialValue: editing.text,
                autofocus: true,
                maxLines: null,
                textAlign: [
                  TextAlign.left,
                  TextAlign.center,
                  TextAlign.right
                ][editing.align],
                style: textStyleFor(editing, _k),
                decoration: const InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    hintText: 'Escribe aquí'),
                onChanged: (v) => _patch({'text': v}, 'text${editing.id}'),
              ),
            ),
        ]);
      });

  Widget _button(IconData icon, String tip, VoidCallback? onTap) =>
      IconButton(icon: Icon(icon), tooltip: tip, onPressed: onTap);

  void _zoomBy(double factor) =>
      setState(() => _zoom = (_zoom * factor).clamp(0.3, 8).toDouble());

  void _openTool(String tool) => setState(() {
        _tool = tool;
        _pinned = _sel;
      });

  void _move(int i, int step) {
    final list = [..._items];
    final e = list.removeAt(i);
    list.insert((i + step).clamp(0, list.length).toInt(), e);
    _set(list);
  }

  String get _bgKey => 'bg:${_face.name}';
  El? get _background => _h.value[_bgKey]?.firstOrNull;

  void _setBackground(List<El> value) =>
      _changed(() => _h.apply({..._h.value, _bgKey: value}));

  Widget _toolPanel() => switch (_tool) {
        'background' => BackgroundPanel(
            onPick: (c, c2) => _setBackground([
                  El(id: 'bg', type: 'rect', x: 0, y: 0, w: 1, h: 1,
                      color: c, color2: c2)
                ]),
            current: _background,
            onStyle: _styleBackground,
            onCustom: _customBackground,
            onClear: () => _setBackground(const []),
            onAll: _background == null
                ? null
                : () {
                    final bg = _background!;
                    _changed(() => _h.apply({
                          ..._h.value,
                          for (final p in widget.net.panels)
                            if (p.id != PanelId.glue) 'bg:${p.id.name}': [bg],
                        }));
                  }),
        'text' => TextPanel(
            onPick: (text, scale, bold) => _create('text',
                w: _panel.width * 0.8,
                h: math.min(_panel.height * 0.2, 20),
                text: text,
                scale: scale,
                bold: bold)),
        'layers' => LayersPanel(
            items: _items,
            selected: _sel,
            onMove: _move,
            onSelect: (id) => setState(() {
                  _multi = {};
                  _sel = _pinned = id;
                })),
        _ => ShapesPanel(
            onPick: (t) => _create(t, h: t == 'line' ? 1 : null)),
      };

  Widget _properties(El e) => PropertiesPanel(
        el: e,
        revision: _rev,
        patch: (p, [tag]) =>
            _patch(p, tag == 'slider' ? 's$_gesture' : tag),
        newTag: () => _gesture++,
        onCopy: _copy,
        onDuplicate: () =>
            _add(e.copy({'id': _newId(), 'x': e.x + 4, 'y': e.y + 4})),
        onDelete: () => _set([..._items]..removeWhere((x) => x.id == e.id)),
        onCenter: () =>
            _patch({'x': _panel.width / 2, 'y': _panel.height / 2}),
      );

  Widget _zoomBar() => Card(
        elevation: 6,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _button(Icons.remove, 'Alejar', () => _zoomBy(1 / 1.25)),
          SizedBox(
              width: 48,
              child: Text('${(_zoom * 100).round()} %',
                  textAlign: TextAlign.center)),
          _button(Icons.add, 'Acercar', () => _zoomBy(1.25)),
          _button(Icons.fit_screen, 'Ajustar al lienzo', () {
            setState(() {
              _zoom = 1;
              _pan = Offset.zero;
            });
          }),
          _button(
              _selectMode ? Icons.select_all : Icons.highlight_alt,
              _selectMode ? 'Salir de selección múltiple' : 'Seleccionar varios',
              () => setState(() => _selectMode = !_selectMode)),
          _button(_snap ? Icons.near_me : Icons.near_me_disabled,
              'Ajuste magnético', () => setState(() => _snap = !_snap)),
          _button(_grid ? Icons.grid_on : Icons.grid_off, 'Cuadrícula',
              () => setState(() => _grid = !_grid)),
        ]),
      );

  Widget _toolButton(IconData icon, String label, VoidCallback? onTap,
      [bool active = false]) {
    final scheme = Theme.of(context).colorScheme;
    final color = onTap == null
        ? scheme.onSurface.withValues(alpha: 0.35)
        : active
            ? scheme.primary
            : scheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 11, color: color)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(
            scaffoldBackgroundColor: const Color(0xFFF7F7F8),
            appBarTheme: const AppBarTheme(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black87,
                centerTitle: false)),
        child: Builder(builder: _buildEditor),
      );

  Widget _buildEditor(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 700;
    final e = _el;
    final showProps = e != null && _sel != _pinned;
    Widget tool(IconData i, String label, String id) => _toolButton(
        i, label, () => _openTool(id), !showProps && _tool == id);
    final tools = [
      tool(Icons.category_outlined, 'Elementos', 'shapes'),
      tool(Icons.title, 'Texto', 'text'),
      _toolButton(Icons.upload_file, 'Importar', _import),
      _toolButton(Icons.image_outlined, 'Imagen', _pickImage),
      _toolButton(Icons.auto_fix_high, 'Quitar fondo', _cutout),
      tool(Icons.format_color_fill, 'Fondo', 'background'),
      tool(Icons.layers_outlined, 'Capas', 'layers'),
      _toolButton(
          Icons.paste,
          'Pegar',
          _clipboard.isEmpty ? null : () => _insert(_clipboard)),
    ];
    const surface = Colors.white;
    Widget panel(Widget child) => Material(color: surface, child: child);
    final workspace = Stack(children: [
      Positioned.fill(child: _canvas()),
      Positioned(
          right: 8,
          bottom: 8,
          child: _isEditing
              ? FilledButton.icon(
                  onPressed: _finishEdit,
                  icon: const Icon(Icons.check),
                  label: const Text('Listo'))
              : _zoomBar()),
    ]);
    return EditorShortcuts(
        focus: _focus,
        actions: _shortcuts,
        child: Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.project.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17)),
          Text(_saving ? 'Guardando…' : 'Todos los cambios guardados',
              style: const TextStyle(fontSize: 11, color: Colors.black54)),
        ]),
        actions: [
          _button(Icons.undo, 'Deshacer',
              _h.canUndo ? () => _step(_h.undo) : null),
          _button(Icons.redo, 'Rehacer',
              _h.canRedo ? () => _step(_h.redo) : null),
          _button(Icons.view_in_ar, 'Vista 3D', () {
            _save();
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        Box3DPage(net: widget.net, design: _h.value,
                        parts: widget.store.loadParts(widget.store.projects
                            .firstWhere((p) => p.id == widget.project.id,
                                orElse: () => widget.project)))));
          }),
          _button(Icons.picture_as_pdf, 'Visor PDF', () {
            _save();
            Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => ViewerPage(
                        store: widget.store,
                        project: widget.project,
                        net: widget.net,
                        design: _h.value)));
          }),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          SizedBox(
            height: 52,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final p in widget.net.panels)
                if (mainFaces.contains(p.id))
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: ChoiceChip(
                      label: Text(p.id.name.startsWith('dust')
                          ? '${p.id.label} ${p.id.name.substring(4)}'
                          : p.id.label),
                      selected: p.id == _face,
                      onSelected: (_) => setState(() {
                        _face = p.id;
                        _sel = null;
                        _editing = null;
                        _multi = {};
                        _zoom = 1;
                        _pan = Offset.zero;
                      }),
                    ),
                  ),
            ]),
          ),
          if (_picked.length > 1)
            _selectionBar()
          else if (e != null && !_isEditing)
            _toolbar(e),
          Expanded(
            child: wide
                ? Row(children: [
                    Container(
                        width: 84,
                        color: surface,
                        child: SingleChildScrollView(
                            child: Column(children: tools))),
                    if (width >= 1100)
                      SizedBox(width: 260, child: panel(_toolPanel())),
                    Expanded(child: workspace),
                    if (width >= 1100)
                      SizedBox(
                          width: 300,
                          child: panel(e == null
                              ? const Center(
                                  child: Padding(
                                      padding: EdgeInsets.all(24),
                                      child: Text(
                                          'Selecciona un elemento para ver sus propiedades.',
                                          textAlign: TextAlign.center)))
                              : _properties(e)))
                    else
                      SizedBox(
                          width: 280,
                          child: panel(
                              showProps ? _properties(e) : _toolPanel())),
                  ])
                : Column(children: [
                    Expanded(child: workspace),
                    if (!_isEditing) ...[
                    SizedBox(
                        height: math.min(
                            260, MediaQuery.sizeOf(context).height * 0.3),
                        child: panel(
                            showProps ? _properties(e) : _toolPanel())),
                    Row(children: [for (final t in tools) Expanded(child: t)]),
                    ],
                  ]),
          ),
        ]),
      ),
    ));
  }
}
