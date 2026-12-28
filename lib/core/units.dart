/// Toda medida se guarda en milímetros; la unidad solo afecta la pantalla.
enum Unit {
  mm(1),
  cm(10);

  const Unit(this.factor);
  final double factor;

  double toMm(double v) => v * factor;
  String format(double mm) {
    final s = (mm / factor).toStringAsFixed(2);
    return s.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}

/// Acepta coma o punto. Devuelve null si no es un número positivo.
double? parseMeasure(String text) {
  final v = double.tryParse(text.trim().replaceAll(',', '.'));
  return (v != null && v.isFinite && v > 0) ? v : null;
}
