import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../domain/box/box_geometry.dart';
import '../../domain/design/design.dart';
import 'text_layout.dart';
import 'shape_path.dart';
import '../../domain/design/transform.dart';

class FacePainter extends CustomPainter {
  FacePainter({
    required this.panel,
    required this.items,
    required this.images,
    required this.origin,
    required this.k,
    required this.selected,
    required this.grid,
    required this.guideX,
    required this.guideY,
    required this.keepRatio,
    this.badge,
    this.background,
    this.export = false,
    this.marked = const [],
    this.groupBox,
    this.marquee,
  });

  final Panel panel;
  final List<El> items;
  final Map<String, ui.Image> images;
  final Offset origin;
  final double k; // píxeles por mm
  final El? selected;
  final bool grid, keepRatio;
  final double? guideX, guideY; // mm
  final String? badge;
  final El? background;
  final bool export; // solo el diseño, sin ayudas del editor
  final List<Rect> marked; // mm
  final Rect? groupBox, marquee; // mm

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    final w = panel.width * k, h = panel.height * k;
    final outline = Path()
      ..addPolygon([
        for (final p in panel.points)
          Offset((p.x - panel.minX) * k, (p.y - panel.minY) * k)
      ], true);
    if (!export) canvas.drawShadow(outline, Colors.black, 4, false);
    canvas.drawPath(outline, Paint()..color = Colors.white);

    canvas.save();
    canvas.clipPath(outline);
    final bg = background;
    if (bg != null) {
      final area = Rect.fromLTWH(0, 0, w, h);
      canvas.drawRect(area, _fill(bg, area));
    }
    for (final e in items) {
      if (!e.hidden) _element(canvas, e);
    }
    final thin = Paint()..color = const Color(0x22000000);
    if (grid) {
      for (var x = 10.0; x < panel.width; x += 10) {
        canvas.drawLine(Offset(x * k, 0), Offset(x * k, h), thin);
      }
      for (var y = 10.0; y < panel.height; y += 10) {
        canvas.drawLine(Offset(0, y * k), Offset(w, y * k), thin);
      }
    }
    canvas.restore();
    if (export) {
      canvas.restore();
      return;
    }

    final guide = Paint()..color = Colors.pink;
    final gx = guideX, gy = guideY;
    if (gx != null) {
      canvas.drawLine(Offset(gx * k, 0), Offset(gx * k, h), guide);
    }
    if (gy != null) {
      canvas.drawLine(Offset(0, gy * k), Offset(w, gy * k), guide);
    }

    // Reglas: marca cada 10 mm, número cada 50 mm.
    final tick = Paint()..color = Colors.black54;
    for (var v = 0; v <= math.max(panel.width, panel.height); v += 10) {
      final len = v % 50 == 0 ? 10.0 : 5.0;
      if (v <= panel.width) {
        canvas.drawLine(Offset(v * k, -6), Offset(v * k, -6 - len), tick);
        if (v % 50 == 0) _label(canvas, '$v', Offset(v * k + 2, -28));
      }
      if (v <= panel.height) {
        canvas.drawLine(Offset(-6, v * k), Offset(-6 - len, v * k), tick);
        if (v % 50 == 0) _label(canvas, '$v', Offset(-32, v * k + 2));
      }
    }

    Rect px(Rect r) =>
        Rect.fromLTRB(r.left * k, r.top * k, r.right * k, r.bottom * k);
    final multi = Paint()
      ..color = const Color(0xFF7C4DFF)
      ..style = PaintingStyle.stroke;
    for (final r in marked) {
      canvas.drawRect(px(r), multi);
    }
    final box = groupBox;
    if (box != null) {
      final r = px(box);
      canvas.drawRect(r, multi..strokeWidth = 2);
      final knob = r.topCenter - const Offset(0, 32);
      canvas.drawLine(r.topCenter, knob, multi);
      canvas.drawCircle(knob, 9, Paint()..color = const Color(0xFF7C4DFF));
      for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
        canvas.drawCircle(c, 7, Paint()..color = Colors.white);
        canvas.drawCircle(c, 7, multi);
      }
    }
    final area = marquee;
    if (area != null) {
      canvas.drawRect(px(area), Paint()..color = const Color(0x337C4DFF));
    }

    final s = selected;
    if (s != null && !s.hidden) {
      canvas.save();
      canvas.translate(s.x * k, s.y * k);
      canvas.rotate(s.rot);
      final r = Rect.fromCenter(
          center: Offset.zero, width: s.w * k, height: s.h * k);
      const accent = Color(0xFF7C4DFF);
      final line = Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawRect(r, line);
      if (!s.locked) {
        for (final (hx, hy) in handlesFor(s, keepRatio)) {
          final at = Offset(hx * r.width / 2, hy * r.height / 2);
          canvas.drawCircle(at, 7, Paint()..color = Colors.white);
          canvas.drawCircle(at, 7, line);
        }
        final top = r.topCenter - const Offset(0, 32);
        canvas.drawLine(r.topCenter, top, line);
        canvas.drawCircle(top, 9, Paint()..color = accent);
      }
      canvas.restore();
      if (badge != null) {
        _label(canvas, badge!,
            Offset(s.x * k - 30, s.y * k + (s.h * k).abs() / 2 + 14));
      }
    }
    canvas.restore();
  }

  void _label(Canvas c, String text, Offset at) {
    final t = TextPainter(
      text: TextSpan(
          text: text,
          style: const TextStyle(color: Colors.black54, fontSize: 10)),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(c, at);
    t.dispose();
  }

  Paint _fill(El e, Rect r) {
    final a = Color(e.color).withValues(alpha: e.opacity);
    final paint = Paint()..color = a;
    if (e.color2 != 0) {
      final colors = [a, Color(e.color2).withValues(alpha: e.opacity)];
      final turn = e.angle * math.pi / 180;
      final half = Offset(math.cos(turn), math.sin(turn)) * (r.longestSide / 2);
      paint.shader = e.radial
          ? ui.Gradient.radial(r.center, r.longestSide / 2, colors)
          : ui.Gradient.linear(r.center - half, r.center + half, colors);
    }
    return paint;
  }

  void _element(Canvas canvas, El e) {
    final w = e.w * k, h = e.h * k;
    final r = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    final color = Color(e.color).withValues(alpha: e.opacity);
    final paint = Paint()
      ..color = color
      ..strokeWidth = e.stroke * k
      ..style = e.stroke > 0 ? PaintingStyle.stroke : PaintingStyle.fill;
    canvas.save();
    canvas.translate(e.x * k, e.y * k);
    canvas.rotate(e.rot);
    canvas.scale(e.flipX ? -1 : 1, e.flipY ? -1 : 1);
    switch (e.type) {
      case 'line':
        canvas.drawRect(r, Paint()..color = color);
      case 'text':
        paintText(canvas, e, k);
      case 'image':
        final img = images[e.asset];
        if (img == null) {
          canvas.drawRect(r, Paint()..color = Colors.black12);
        } else {
          if (e.mask.isNotEmpty) {
            canvas.clipPath(shapePath(e.mask, r.inflate(e.outline * k)));
          }
          final iw = img.width.toDouble(), ih = img.height.toDouble();
          final src = Rect.fromLTRB(iw * e.cropL, ih * e.cropT,
              iw * (1 - e.cropR), ih * (1 - e.cropB));
          if (e.outline > 0) {
            // Silueta teñida y desplazada en círculo: sigue el canal alfa.
            canvas.saveLayer(
                null, Paint()..color = Color.fromRGBO(0, 0, 0, e.opacity));
            final tint = Paint()
              ..colorFilter =
                  ColorFilter.mode(Color(e.outlineColor), BlendMode.srcIn)
              ..filterQuality = FilterQuality.medium;
            for (var ring = 1; ring <= 3; ring++) {
              final d = e.outline * k * ring / 3;
              for (var i = 0; i < 32; i++) {
                final a = i * math.pi / 16;
                canvas.drawImageRect(img, src,
                    r.shift(Offset(math.cos(a) * d, math.sin(a) * d)), tint);
              }
            }
            canvas.restore();
          }
          canvas.drawImageRect(
              img,
              src,
              r,
              Paint()
                ..color = Color.fromRGBO(0, 0, 0, e.opacity)
                ..filterQuality = FilterQuality.medium);
        }
      default:
        canvas.drawPath(shapePath(e.type, r), paint..shader = _fill(e, r).shader);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FacePainter old) => true;
}
