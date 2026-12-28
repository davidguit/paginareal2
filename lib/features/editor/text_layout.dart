import 'package:flutter/material.dart';
import '../../domain/design/design.dart';
import 'font_catalog.dart';

/// Familias incluidas en la app: clave -> nombre visible.
final fonts = <String, String>{
  '': 'Sistema',
  for (final list in fontCatalog.values)
    for (final name in list) name: name,
};

/// Estilo único para el lienzo y la edición directa. [k] = píxeles por mm.
TextStyle textStyleFor(El e, double k) => TextStyle(
      color: Color(e.color).withValues(alpha: e.opacity),
      fontFamily: e.font.isEmpty ? null : e.font,
      fontSize: e.fontSize * k,
      fontWeight: e.bold ? FontWeight.bold : FontWeight.normal,
      fontVariations: [FontVariation('wght', e.bold ? 700 : 400)],
      fontStyle: e.italic ? FontStyle.italic : FontStyle.normal,
      decoration: TextDecoration.combine([
        if (e.underline) TextDecoration.underline,
        if (e.strike) TextDecoration.lineThrough,
      ]),
      letterSpacing: e.letterSpacing * k,
      height: e.lineHeight == 0 ? null : e.lineHeight,
    );

String shownText(El e) => e.upper ? e.text.toUpperCase() : e.text;

TextPainter layoutText(El e, double k) => TextPainter(
      text: TextSpan(text: shownText(e), style: textStyleFor(e, k)),
      textAlign: [TextAlign.left, TextAlign.center, TextAlign.right][e.align],
      textDirection: TextDirection.ltr,
    )..layout(minWidth: e.w * k, maxWidth: e.w * k);

/// Alto en mm que necesita el texto con el ancho actual del cuadro.
double textHeightMm(El e) {
  final painter = layoutText(e, 10);
  final height = painter.height / 10;
  painter.dispose();
  return height;
}

/// Dibuja el texto centrado en el origen, con sus efectos en capas.
void paintText(Canvas canvas, El e, double k) {
  final w = e.w * k;
  final base = textStyleFor(e, k);
  final align = [TextAlign.left, TextAlign.center, TextAlign.right][e.align];
  void layer(TextStyle style, [Offset shift = Offset.zero]) {
    final t = TextPainter(
      text: TextSpan(text: shownText(e), style: style),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: w, maxWidth: w);
    t.paint(canvas, Offset(-w / 2, -t.height / 2) + shift);
    t.dispose();
  }

  // copyWith no admite foreground junto con color: se crea sin color.
  TextStyle painted(Paint paint) => TextStyle(
        foreground: paint,
        fontFamily: base.fontFamily,
        fontSize: base.fontSize,
        fontWeight: base.fontWeight,
        fontVariations: base.fontVariations,
        fontStyle: base.fontStyle,
        letterSpacing: base.letterSpacing,
        height: base.height,
        decoration: base.decoration,
      );

  if (e.shadow > 0) {
    layer(
        base.copyWith(color: Color(e.shadowColor), shadows: [
          Shadow(
              color: Color(e.shadowColor), blurRadius: e.shadowBlur * k)
        ]),
        Offset(e.shadow * k, e.shadow * k));
  }
  if (e.glow > 0) {
    final glow = Shadow(color: Color(e.glowColor), blurRadius: e.glow * k);
    layer(base.copyWith(shadows: [glow, glow, glow]));
  }
  if (e.depth > 0) {
    final side = Color.lerp(Color(e.color), Colors.black, 0.55)!;
    for (var i = 8; i > 0; i--) {
      final d = e.depth * k * i / 8;
      layer(base.copyWith(color: side), Offset(d, d));
    }
  }
  if (e.outline > 0) {
    layer(painted(Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = e.outline * k * (e.hollow ? 1 : 2)
      ..color = Color(e.hollow ? e.color : e.outlineColor)
          .withValues(alpha: e.opacity)));
  }
  if (e.hollow) return;
  if (e.color2 == 0) {
    layer(base);
  } else {
    layer(painted(Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(e.color).withValues(alpha: e.opacity),
          Color(e.color2).withValues(alpha: e.opacity)
        ],
      ).createShader(
          Rect.fromCenter(center: Offset.zero, width: w, height: e.h * k))));
  }
}
