import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../data/asset_store.dart';
import '../../domain/box/box_geometry.dart';
import '../../domain/box/box_model.dart';
import '../../domain/box/separate_faces.dart';
import '../../domain/design/design.dart';
import '../export/piece_painter.dart';

class Box3DPage extends StatefulWidget {
  const Box3DPage(
      {super.key, required this.net, required this.design, required this.parts});
  final BoxNet net;
  final Design design;
  final Map<PanelId, FacePart> parts;
  @override
  State<Box3DPage> createState() => _ViewerState();
}

class _ViewerState extends State<Box3DPage>
    with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(
      vsync: this, duration: const Duration(seconds: 4), value: 1);
  late final double _w = widget.net.panel(PanelId.front).width,
      _h = widget.net.panel(PanelId.front).height,
      _d = widget.net.panel(PanelId.top).height;
  late final _model = buildModel(_w, _h, _d, widget.parts);
  final _tex = <PanelId, ui.Image>{};
  final _moved = <String, P3>{};
  final _spin = <String, double>{};
  final _folds = <String, double>{};
  double _yaw = -0.6, _pitch = 0.4, _zoom = 1, _start = 1, _explode = 0;
  bool _moving = false;
  String? _sel;
  // Polígonos en pantalla del último dibujo, de atrás hacia delante.
  final _drawn = <(String, Path)>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final images = await AssetStore().loadAll(widget.design);
    for (final p in widget.net.panels) {
      final k = 1024 / math.max(p.width, p.height);
      final rec = ui.PictureRecorder();
      paintFaceDesign(Canvas(rec), p, widget.design, images, k);
      final picture = rec.endRecording();
      final img = await picture.toImage(
          (p.width * k).ceil(), (p.height * k).ceil());
      picture.dispose();
      if (!mounted) return;
      setState(() => _tex[p.id] = img);
    }
    for (final i in images.values) {
      i.dispose();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    for (final t in _tex.values) {
      t.dispose();
    }
    super.dispose();
  }

  String? _hit(Offset at) {
    for (final (id, path) in _drawn.reversed) {
      if (path.contains(at)) return id;
    }
    return null;
  }

  /// Arrastre en pantalla convertido a desplazamiento en el espacio.
  void _move(Offset delta, double scale) {
    final dx = delta.dx / scale, dy = delta.dy / scale;
    final z1 = -dy * math.sin(_pitch);
    final old = _moved[_sel!] ?? (x: 0.0, y: 0.0, z: 0.0);
    _moved[_sel!] = (
      x: old.x + dx * math.cos(_yaw) - z1 * math.sin(_yaw),
      y: old.y + dy * math.cos(_pitch),
      z: old.z + dx * math.sin(_yaw) + z1 * math.cos(_yaw),
    );
  }


  (Offset, double) Function(Part, Pt)? _project;
  String? _drag;
  double _twist = 0;

  void _start3d(ScaleStartDetails d) {
    _start = _zoom;
    _twist = 0;
    _drag = null;
    if (_moving) return;
    final id = _hit(d.localFocalPoint);
    if (id != null && _model.firstWhere((p) => p.id == id).hinge != null) {
      _anim.stop();
      setState(() => _sel = _drag = id);
    }
  }

  /// Dobla la pieza siguiendo el dedo, según cómo se ve su giro en pantalla.
  void _foldBy(String id, Offset delta) {
    final part = _model.firstWhere((p) => p.id == id);
    final v = _folds[id] ??
        ((_anim.value - part.from) / (part.to - part.from)).clamp(0.0, 1.0);
    final step = v < 0.95 ? 0.05 : -0.05;
    _folds[id] = v;
    final a = _project!(part, part.center).$1;
    _folds[id] = v + step;
    final g = _project!(part, part.center).$1 - a;
    final change = g.distance < 2
        ? -delta.dy / 200
        : (delta.dx * g.dx + delta.dy * g.dy) / g.distanceSquared * step;
    _folds[id] = (v + change.clamp(-0.2, 0.2)).clamp(0.0, 1.0).toDouble();
  }

  void _rotate(Offset delta) {
    _yaw -= delta.dx * 0.01;
    _pitch = (_pitch + delta.dy * 0.01)
        .clamp(-math.pi / 2, math.pi / 2)
        .toDouble();
  }

  void _turn(double degrees) =>
      _spin[_sel!] = (_spin[_sel!] ?? 0) + degrees;

  void _play(double target) {
    setState(_folds.clear);
    _anim.animateTo(target);
  }

  void _reset() {
    setState(() {
      _moved.clear();
      _spin.clear();
      _folds.clear();
      _explode = 0;
      _yaw = -0.6;
      _pitch = 0.4;
      _zoom = 1;
      _sel = null;
      _moving = false;
    });
    _anim.animateTo(1);
  }

  @override
  Widget build(BuildContext context) {
    final sel = _sel;
    return Scaffold(
      appBar: AppBar(title: const Text('Vista 3D')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final scale = _zoom *
                  box.biggest.shortestSide /
                  math.max(2 * (_w + _d), _h + 2 * _d);
              return Listener(
                onPointerSignal: (e) {
                  if (e is PointerScrollEvent) {
                    setState(() => _zoom =
                        (_zoom * (e.scrollDelta.dy > 0 ? 0.9 : 1.1))
                            .clamp(0.3, 6)
                            .toDouble());
                  }
                },
                child: GestureDetector(
                  onTapUp: (d) =>
                      setState(() => _sel = _hit(d.localPosition)),
                  onScaleStart: _start3d,
                  onScaleUpdate: (d) => setState(() {
                    if (d.pointerCount > 1) {
                      _drag = null;
                      _zoom = (_start * d.scale).clamp(0.3, 6).toDouble();
                      if (_sel != null) {
                        _turn((d.rotation - _twist) * 180 / math.pi);
                      }
                      _twist = d.rotation;
                      _rotate(d.focalPointDelta);
                    } else if (_drag != null) {
                      _foldBy(_drag!, d.focalPointDelta);
                    } else if (_moving && _sel != null) {
                      _move(d.focalPointDelta, scale);
                    } else {
                      _rotate(d.focalPointDelta);
                    }
                  }),
                  child: AnimatedBuilder(
                    animation: _anim,
                    builder: (_, __) => CustomPaint(
                        size: Size.infinite, painter: _BoxPainter(this, scale)),
                  ),
                ),
              );
            }),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(sel == null
                ? 'Arrastra una cara o pestaña para doblarla; el fondo para girar.'
                : _model.firstWhere((p) => p.id == sel).face.label),
          ),
          Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
            OutlinedButton(
                onPressed: () => _play(0), child: const Text('Abrir caja')),
            OutlinedButton(
                onPressed: () => _play(1), child: const Text('Cerrar caja')),
            OutlinedButton(
                onPressed: () {
                  setState(() {
                    _moved.clear();
                    _spin.clear();
                    _explode = 0;
                  });
                  _play(1);
                },
                child: const Text('Ensamblar todo')),
            OutlinedButton(
                onPressed: _reset, child: const Text('Restablecer')),
            FilterChip(
                label: const Text('Separar'),
                selected: _explode > 0,
                onSelected: (v) => setState(() => _explode = v ? 0.6 : 0)),
            if (sel != null) ...[
              FilterChip(
                  label: const Text('Mover pieza'),
                  selected: _moving,
                  onSelected: (v) => setState(() => _moving = v)),
              IconButton(
                  tooltip: 'Girar pieza a la izquierda',
                  icon: const Icon(Icons.rotate_left),
                  onPressed: () => setState(() => _turn(-15))),
              IconButton(
                  tooltip: 'Girar pieza a la derecha',
                  icon: const Icon(Icons.rotate_right),
                  onPressed: () => setState(() => _turn(15))),
            ],
          ]),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.s, this.scale);
  final _ViewerState s;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final t = s._anim.value;
    final cx = ui.lerpDouble(s._w + s._d / 2, s._w / 2, t)!;
    final cy = s._h / 2, cz = s._d / 2 * t;

    (Offset, double) view(Part part, Pt p) {
      var q = part.fold(p, t, s._folds);
      // Giro y desplazamiento de la pieza; las pestañas siguen a su cara.
      for (final id in [part.id, if (part.isFlap) part.face.name]) {
        final turn = (s._spin[id] ?? 0) * math.pi / 180;
        if (turn != 0) {
          final owner = s._model.firstWhere((o) => o.id == id);
          final c = owner.fold(owner.center, t, s._folds);
          final x = q.x - c.x, z = q.z - c.z;
          q = (
            x: c.x + x * math.cos(turn) - z * math.sin(turn),
            y: q.y,
            z: c.z + x * math.sin(turn) + z * math.cos(turn),
          );
        }
        final m = s._moved[id];
        if (m != null) q = (x: q.x + m.x, y: q.y + m.y, z: q.z + m.z);
      }
      // Separar: cada cara se aleja del centro junto con sus pestañas.
      final face = s._model.firstWhere((o) => o.id == part.face.name);
      final c = face.fold(face.center, t, s._folds);
      final e = s._explode * 0.8;
      final x = q.x - cx + (c.x - cx) * e;
      final y = q.y - cy + (c.y - cy) * e;
      final z = q.z - cz + (c.z - cz) * e;
      final x1 = x * math.cos(s._yaw) + z * math.sin(s._yaw);
      final z1 = -x * math.sin(s._yaw) + z * math.cos(s._yaw);
      final y2 = y * math.cos(s._pitch) - z1 * math.sin(s._pitch);
      final z2 = y * math.sin(s._pitch) + z1 * math.cos(s._pitch);
      return (size.center(Offset(x1, y2) * scale), z2);
    }

    final closed = t > 0.999 &&
        s._explode == 0 &&
        s._moved.isEmpty &&
        s._spin.isEmpty &&
        s._folds.isEmpty;
    double depth(Part p) =>
        p.points.map((q) => view(p, q).$2).reduce((a, b) => a + b) /
            p.points.length +
        (p.isFlap ? (closed ? 1e6 : s._d * 0.05 * t) : 0);
    final order = [for (final p in s._model) (depth(p), p)]
      ..sort((a, b) => b.$1.compareTo(a.$1));

    s._project = view;
    s._drawn.clear();
    for (final (_, part) in order) {
      final screen = [for (final p in part.points) view(part, p).$1];
      final path = Path()..addPolygon(screen, true);
      s._drawn.add((part.id, path));
      final minX = part.points.map((p) => p.x).reduce(math.min);
      final minY = part.points.map((p) => p.y).reduce(math.min);
      final w = part.points.map((p) => p.x).reduce(math.max) - minX;
      final h = part.points.map((p) => p.y).reduce(math.max) - minY;
      final o = view(part, (x: minX, y: minY)).$1;
      final ax = (view(part, (x: minX + w, y: minY)).$1 - o) / w;
      final ay = (view(part, (x: minX, y: minY + h)).$1 - o) / h;
      final outside = ax.dx * ay.dy - ax.dy * ay.dx > 0;
      final img = s._tex[part.design];
      canvas.drawPath(path, Paint()..color = const Color(0xFFD7BE93));
      if (outside && img != null) {
        canvas.save();
        canvas.clipPath(path);
        canvas.transform(Matrix4(ax.dx, ax.dy, 0, 0, ay.dx, ay.dy, 0, 0, 0, 0,
                1, 0, o.dx, o.dy, 0, 1)
            .storage);
        canvas.drawImageRect(
            img,
            Offset.zero & Size(img.width.toDouble(), img.height.toDouble()),
            Rect.fromLTWH(0, 0, w, h),
            Paint()..filterQuality = FilterQuality.medium);
        canvas.restore();
      }
      final selected = part.id == s._sel;
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = selected ? 3 : 1
            ..color =
                selected ? const Color(0xFF7C4DFF) : const Color(0x99000000));
    }
  }

  @override
  bool shouldRepaint(_BoxPainter old) => true;
}
