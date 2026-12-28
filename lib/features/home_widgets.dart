import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../domain/box/box_geometry.dart';
import '../core/theme.dart';

/// Caja isométrica decorativa.
class BoxArt extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    void face(List<(double, double)> pts, Color color) => canvas.drawPath(
        Path()
          ..addPolygon([for (final p in pts) Offset(p.$1 * s, p.$2 * s)], true),
        Paint()..color = color);
    face([(.5, .08), (.9, .28), (.5, .48), (.1, .28)], const Color(0xFFF3EEFF));
    face([(.1, .28), (.5, .48), (.5, .94), (.1, .73)], const Color(0xFFC4B0FF));
    face([(.5, .48), (.9, .28), (.9, .73), (.5, .94)], const Color(0xFF9D7BFF));
    final ribbon = Paint()
      ..color = const Color(0xFF5B2FD6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * .06;
    canvas.drawPath(
        Path()
          ..moveTo(.3 * s, .84 * s)
          ..lineTo(.3 * s, .38 * s)
          ..lineTo(.7 * s, .18 * s)
          ..moveTo(.7 * s, .84 * s)
          ..lineTo(.7 * s, .38 * s)
          ..lineTo(.3 * s, .18 * s),
        ribbon);
    canvas.drawOval(Rect.fromLTWH(.35 * s, .17 * s, .15 * s, .1 * s), ribbon);
    canvas.drawOval(Rect.fromLTWH(.5 * s, .17 * s, .15 * s, .1 * s), ribbon);
  }

  @override
  bool shouldRepaint(BoxArt old) => false;
}

class HeroBanner extends StatelessWidget {
  const HeroBanner({super.key, required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            gradient: brand,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x667C4DFF),
                  blurRadius: 24,
                  offset: Offset(0, 10))
            ]),
        child: Row(children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('¡Bienvenido a EVROM 3D!',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Diseña, personaliza y da vida a tus ideas.',
                      style: TextStyle(color: Colors.white)),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: violet),
                      onPressed: onCreate,
                      icon: const Icon(Icons.add),
                      label: const Text('Nuevo proyecto')),
                ]),
          ),
          if (MediaQuery.sizeOf(context).width >= 520)
            CustomPaint(size: const Size(150, 150), painter: BoxArt()),
        ]),
      );
}

class QuickCard extends StatelessWidget {
  const QuickCard(this.icon, this.title, this.hint, this.colors, this.onTap,
      {super.key});
  final IconData icon;
  final String title, hint;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 190,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration:
                BoxDecoration(gradient: LinearGradient(colors: colors)),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, size: 40, color: violet),
                      const SizedBox(height: 12),
                      Text(title,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(hint, style: const TextStyle(fontSize: 12)),
                    ]),
              ),
            ),
          ),
        ),
      );
}

class SideMenu extends StatelessWidget {
  const SideMenu(
      {super.key,
      required this.tabs,
      required this.selected,
      required this.onSelected});
  final List<(IconData, String)> tabs;
  final int selected;
  final void Function(int) onSelected;

  @override
  Widget build(BuildContext context) => Container(
        width: 200,
        color: const Color(0xFFF1ECFF),
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Row(children: [
            CustomPaint(size: const Size(36, 36), painter: BoxArt()),
            const SizedBox(width: 8),
            const Text('EVROM 3D',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ]),
          const SizedBox(height: 20),
          for (final (i, t) in tabs.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                decoration: BoxDecoration(
                    gradient: i == selected ? brand : null,
                    borderRadius: BorderRadius.circular(16)),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    leading: Icon(t.$1,
                        color: i == selected ? Colors.white : violet),
                    title: Text(t.$2,
                        style: TextStyle(
                            color: i == selected ? Colors.white : ink)),
                    onTap: () => onSelected(i),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// Miniatura real: plano desplegado y caja armada con las medidas del proyecto.
class NetPreview extends CustomPainter {
  NetPreview(this.net, this.w, this.h, this.d);
  final BoxNet? net;
  final double w, h, d;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = violet;
    final n = net;
    if (n != null) {
      final k = math.min(
          size.width * .58 / n.width, size.height * .82 / n.height);
      final pts = [for (final p in n.panels) ...p.points];
      final left = pts.map((p) => p.x).reduce(math.min);
      final top = pts.map((p) => p.y).reduce(math.min);
      for (final p in n.panels) {
        final path = Path()
          ..addPolygon([
            for (final q in p.points)
              Offset(10 + (q.x - left) * k, 10 + (q.y - top) * k)
          ], true);
        canvas.drawPath(path, Paint()..color = const Color(0xF2FFFFFF));
        canvas.drawPath(path, line);
      }
    }
    // Caja armada en isométrico, con sus proporciones.
    final u = math.min(
        size.width * .3 / ((w + d) * .87), size.height * .8 / (h + (w + d) / 2));
    final o = Offset(size.width * .68 + d * u * .87,
        size.height * .9 - h * u - (w + d) * u * .5);
    final a = Offset(.87 * w * u, .5 * w * u);
    final b = Offset(-.87 * d * u, .5 * d * u);
    final down = Offset(0, h * u);
    void face(List<Offset> p, Color c) =>
        canvas.drawPath(Path()..addPolygon(p, true), Paint()..color = c);
    face([o, o + a, o + a + b, o + b], const Color(0xFFF3EEFF));
    face([o + b, o + a + b, o + a + b + down, o + b + down],
        const Color(0xFFB59CFF));
    face([o + a, o + a + b, o + a + b + down, o + a + down],
        const Color(0xFF8E6CF0));
  }

  @override
  bool shouldRepaint(NetPreview old) => true;
}

/// Fondo del estudio 2D: degradado lavanda y cuadrícula suave.
class StudioCanvas extends StatelessWidget {
  const StudioCanvas({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF8F5FF), Color(0xFFDDD1FF)])),
        child: CustomPaint(painter: _Grid(), child: child),
      );
}

class _Grid extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x267C4DFF);
    for (var x = 0.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = 0.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}
