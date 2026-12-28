import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Envuelve toda la app para poder leer los colores visibles.
final screenKey = GlobalKey();

Future<ui.Image?> captureScreen() async {
  final box = screenKey.currentContext?.findRenderObject();
  if (box is! RenderRepaintBoundary) return null;
  try {
    return await box.toImage();
  } catch (_) {
    return null;
  }
}

/// Muestra la captura y devuelve el color (ARGB) donde se suelte el dedo.
Future<int?> pickFromScreen(BuildContext context, ui.Image shot) async {
  final data = await shot.toByteData();
  if (data == null || !context.mounted) return null;
  return showGeneralDialog<int>(
    context: context,
    pageBuilder: (_, __, ___) => _Dropper(shot, data),
  );
}

class _Dropper extends StatefulWidget {
  const _Dropper(this.shot, this.data);
  final ui.Image shot;
  final ByteData data;
  @override
  State<_Dropper> createState() => _DropperState();
}

class _DropperState extends State<_Dropper> {
  Offset? _at;
  int _color = 0xFFFFFFFF;

  void _read(Offset p) {
    final x = p.dx.round().clamp(0, widget.shot.width - 1);
    final y = p.dy.round().clamp(0, widget.shot.height - 1);
    final i = (y * widget.shot.width + x) * 4;
    setState(() {
      _at = p;
      _color = 0xFF000000 |
          (widget.data.getUint8(i) << 16) |
          (widget.data.getUint8(i + 1) << 8) |
          widget.data.getUint8(i + 2);
    });
  }

  @override
  Widget build(BuildContext context) {
    final at = _at;
    return Material(
      child: GestureDetector(
        onPanDown: (d) => _read(d.localPosition),
        onPanUpdate: (d) => _read(d.localPosition),
        onPanEnd: (_) => Navigator.pop(context, _color),
        onTap: () => Navigator.pop(context, _color),
        child: Stack(children: [
          Positioned(
              left: 0,
              top: 0,
              child: RawImage(
                  image: widget.shot,
                  width: widget.shot.width.toDouble(),
                  height: widget.shot.height.toDouble())),
          if (at != null)
            Positioned(
              left: at.dx - 32,
              top: at.dy - 96,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                    color: Color(_color),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: const [BoxShadow(blurRadius: 8)]),
              ),
            ),
        ]),
      ),
    );
  }
}
