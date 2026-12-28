import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/box/box_geometry.dart';

class NetPainter extends CustomPainter {
  NetPainter(this.net);
  final BoxNet net;

  @override
  void paint(Canvas canvas, Size size) {
    // Una sola escala para ambos ejes: el plano nunca se deforma.
    final k = math.min(size.width / net.width, size.height / net.height);
    canvas.translate(
        (size.width - net.width * k) / 2, (size.height - net.height * k) / 2);
    Offset o(Pt p) => Offset(p.x * k, p.y * k);

    for (final s in net.segments) {
      final fold = s.type == LineType.fold;
      final paint = Paint()
        ..color = fold ? Colors.blue : Colors.red
        ..strokeWidth = 1.2;
      final a = o(s.a), b = o(s.b);
      if (!fold) {
        canvas.drawLine(a, b, paint);
        continue;
      }
      final length = (b - a).distance;
      final dir = (b - a) / length;
      for (var d = 0.0; d < length; d += 7) {
        canvas.drawLine(a + dir * d, a + dir * math.min(d + 4, length), paint);
      }
    }

    for (final p in net.panels) {
      final text = TextPainter(
        text: TextSpan(
          text: '${p.id.label}\n${p.width.toStringAsFixed(1)} × '
              '${p.height.toStringAsFixed(1)}',
          style: const TextStyle(color: Colors.black87, fontSize: 9),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      if (text.width < p.width * k && text.height < p.height * k) {
        final center = Offset((p.minX + p.maxX) / 2, (p.minY + p.maxY) / 2) * k;
        text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
      }
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(NetPainter old) => old.net != net;
}
