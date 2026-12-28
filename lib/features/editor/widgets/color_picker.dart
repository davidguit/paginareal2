import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' as ui;
import 'eyedropper.dart';

/// Selector único de color. Avisa cada cambio; al cancelar restaura.
Future<void> showColorPicker(BuildContext context,
    {required int color,
    double opacity = 1,
    required void Function(int color, double opacity) onChanged}) async {
  // Se captura antes de abrir el panel, para que no tape el diseño.
  final shot = await captureScreen();
  if (!context.mounted) return;
  final keep = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    barrierColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 440),
    builder: (_) => _Picker(
        initial: Color(color).withValues(alpha: opacity),
        shot: shot,
        onChanged: onChanged),
  );
  shot?.dispose();
  if (keep != true) onChanged(color, opacity);
}

class _Picker extends StatefulWidget {
  const _Picker(
      {required this.initial, required this.shot, required this.onChanged});
  final ui.Image? shot;
  final Color initial;
  final void Function(int, double) onChanged;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  late HSVColor _c = HSVColor.fromColor(widget.initial);
  List<String> _recent = [], _favorites = [];
  int _rev = 0;

  int get _argb => _c.toColor().toARGB32() | 0xFF000000;
  String get _hex =>
      (_argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _recent = p.getStringList('colors_recent') ?? [];
        _favorites = p.getStringList('colors_favorite') ?? [];
      });
    });
  }

  void _set(HSVColor next) {
    setState(() => _c = next);
    widget.onChanged(_argb, next.alpha);
  }

  void _setHex(String text) {
    final clean = text.replaceAll('#', '').trim();
    final n = int.tryParse(clean, radix: 16);
    if (clean.length != 6 || n == null) return;
    _set(HSVColor.fromColor(Color(0xFF000000 | n)).withAlpha(_c.alpha));
  }

  Future<void> _store(String key, List<String> list) async =>
      (await SharedPreferences.getInstance()).setStringList(key, list);

  Widget _slider(String label, double value, double max,
          void Function(double) onChanged) =>
      Row(children: [
        SizedBox(width: 52, child: Text('$label ${value.round()}')),
        Expanded(
          child: Slider(
              value: value.clamp(0, max).toDouble(),
              max: max,
              onChanged: (v) {
                _rev++;
                onChanged(v);
              }),
        ),
      ]);

  Widget _chips(List<String> list) => Wrap(children: [
        for (final hex in list)
          IconButton(
            tooltip: '#$hex',
            icon: Icon(Icons.circle,
                color: Color(0xFF000000 | int.parse(hex, radix: 16))),
            onPressed: () {
              _rev++;
              _setHex(hex);
            },
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final rgb = _c.toColor();
    final hsl = HSLColor.fromColor(rgb);
    void fromRgb(int r, int g, int b) => _set(
        HSVColor.fromColor(Color.fromARGB(255, r, g, b)).withAlpha(_c.alpha));
    int byte(double v) => (v * 255).round();
    final r = byte(rgb.r), g = byte(rgb.g), b = byte(rgb.b);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          LayoutBuilder(builder: (context, box) {
            void pick(Offset p) {
              _rev++;
              _set(_c
                  .withSaturation((p.dx / box.maxWidth).clamp(0, 1).toDouble())
                  .withValue(1 - (p.dy / 180).clamp(0, 1).toDouble()));
            }

            return GestureDetector(
              onTapDown: (d) => pick(d.localPosition),
              // Arrastres separados para ganar al desplazamiento de la lista.
              onVerticalDragUpdate: (d) => pick(d.localPosition),
              onHorizontalDragUpdate: (d) => pick(d.localPosition),
              child: SizedBox(
                  height: 180,
                  child: CustomPaint(
                      size: Size.infinite, painter: _Square(_c))),
            );
          }),
          _slider('Tono', _c.hue, 360, (v) => _set(_c.withHue(v))),
          _slider('Alfa %', _c.alpha * 100, 100,
              (v) => _set(_c.withAlpha(v / 100))),
          Row(children: [
            Container(width: 44, height: 44, color: _c.toColor()),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                key: ValueKey(_rev),
                initialValue: _hex,
                decoration: const InputDecoration(labelText: 'HEX'),
                onChanged: _setHex,
              ),
            ),
            IconButton(
                tooltip: 'Cuentagotas',
                icon: const Icon(Icons.colorize),
                onPressed: widget.shot == null
                    ? null
                    : () async {
                        final c = await pickFromScreen(context, widget.shot!);
                        if (c == null || !mounted) return;
                        _rev++;
                        _set(HSVColor.fromColor(Color(c)));
                      }),
            IconButton(
                tooltip: 'Copiar HEX',
                icon: const Icon(Icons.copy),
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: '#$_hex'))),
            IconButton(
                tooltip: 'Pegar HEX',
                icon: const Icon(Icons.paste),
                onPressed: () async {
                  final data = await Clipboard.getData('text/plain');
                  if (!mounted || data?.text == null) return;
                  _rev++;
                  _setHex(data!.text!);
                }),
            IconButton(
                tooltip: 'Favorito',
                icon: Icon(_favorites.contains(_hex)
                    ? Icons.star
                    : Icons.star_border),
                onPressed: () {
                  setState(() => _favorites = _favorites.contains(_hex)
                      ? [..._favorites.where((h) => h != _hex)]
                      : [_hex, ..._favorites]);
                  _store('colors_favorite', _favorites);
                }),
          ]),
          const Text('RGB'),
          _slider('R', r.toDouble(), 255, (v) => fromRgb(v.round(), g, b)),
          _slider('G', g.toDouble(), 255, (v) => fromRgb(r, v.round(), b)),
          _slider('B', b.toDouble(), 255, (v) => fromRgb(r, g, v.round())),
          const Text('HSL'),
          for (final (label, value, max, make) in [
            ('H', hsl.hue, 360.0, (double v) => hsl.withHue(v)),
            ('S %', hsl.saturation * 100, 100.0,
                (double v) => hsl.withSaturation(v / 100)),
            ('L %', hsl.lightness * 100, 100.0,
                (double v) => hsl.withLightness(v / 100)),
          ])
            _slider(
                label,
                value,
                max,
                (v) => _set(HSVColor.fromColor(make(v).toColor())
                    .withAlpha(_c.alpha))),
          if (_favorites.isNotEmpty) ...[
            const Text('Favoritos'),
            _chips(_favorites)
          ],
          if (_recent.isNotEmpty) ...[const Text('Recientes'), _chips(_recent)],
          FilledButton(
            onPressed: () {
              _store('colors_recent',
                  [_hex, ..._recent.where((h) => h != _hex)].take(12).toList());
              Navigator.pop(context, true);
            },
            child: const Text('Aplicar'),
          ),
        ]),
      ),
    );
  }
}

class _Square extends CustomPainter {
  _Square(this.c);
  final HSVColor c;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final hue = HSVColor.fromAHSV(1, c.hue, 1, 1).toColor();
    canvas.drawRect(
        area,
        Paint()
          ..shader = LinearGradient(colors: [Colors.white, hue])
              .createShader(area));
    canvas.drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Colors.black]).createShader(area));
    final at =
        Offset(c.saturation * size.width, (1 - c.value) * size.height);
    canvas.drawCircle(
        at,
        9,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Square old) => old.c != c;
}
