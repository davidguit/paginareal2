import 'package:evrom_box_design/domain/design/design.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const e = El(id: '1', type: 'text', x: 5, y: 6, w: 20, h: 10, text: 'Hola');

  test('el diseño sobrevive a JSON', () {
    final back = designFromJson(designToJson({'front': [e]}));
    expect(back['front']!.single.toJson(), e.toJson());
  });

  test('abre diseños guardados antes de la Etapa 2', () {
    final old = e.toJson()
      ..remove('font')
      ..remove('letterSpacing')
      ..remove('lineHeight');
    final loaded = El.fromJson(old);
    expect(loaded.font, '');
    expect(loaded.lineHeight, 0);
  });

  test('deshacer, rehacer y agrupación por gesto', () {
    final h = History(0)
      ..apply(1, 'g')
      ..apply(2, 'g');
    h.undo();
    expect(h.value, 0);
    h.redo();
    expect(h.value, 2);
  });

  test('guarda efectos y abre diseños sin ellos', () {
    final neon = e.copy({'glow': 3, 'hollow': true});
    expect(El.fromJson(neon.toJson()).glow, 3);
    final old = e.toJson()..remove('glow')..remove('hollow');
    expect(El.fromJson(old).hollow, false);
  });
}
