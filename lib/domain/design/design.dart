/// Modelo del diseño: medidas en mm, (x, y) = centro respecto a la cara.
library;

class El {
  const El({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.rot = 0,
    this.opacity = 1,
    this.color = 0xFF222222,
    this.stroke = 0,
    this.text = '',
    this.fontSize = 8,
    this.align = 1,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.flipX = false,
    this.flipY = false,
    this.hidden = false,
    this.locked = false,
    this.asset,
    this.name = '',
    this.group = '',
    this.color2 = 0,
    this.shadow = 0,
    this.shadowBlur = 1,
    this.shadowColor = 0x99000000,
    this.glow = 0,
    this.glowColor = 0xFF00E5FF,
    this.outline = 0,
    this.outlineColor = 0xFF000000,
    this.depth = 0,
    this.hollow = false,
    this.strike = false,
    this.upper = false,
    this.radial = false,
    this.angle = 45,
    this.cropL = 0,
    this.cropT = 0,
    this.cropR = 0,
    this.cropB = 0,
    this.mask = '',
    this.font = '',
    this.letterSpacing = 0,
    this.lineHeight = 0,
  });

  /// type: text, image, rect, ellipse, triangle, star, line.
  final String id, type, text, name;
  final double x, y, w, h, rot, opacity, stroke, fontSize;
  final int color, align;
  final String group; // '' = sin grupo
  final int color2; // 0 = color sólido; otro = degradado
  final double cropL, cropT, cropR, cropB; // fracción recortada de la imagen
  final String mask; // figura usada como marco de la imagen
  final double shadow, shadowBlur, glow, outline, depth; // efectos, en mm
  final int shadowColor, glowColor, outlineColor;
  final bool hollow, strike, upper, radial;
  final double angle; // dirección del degradado, en grados
  final String font; // '' = tipografía del sistema
  final double letterSpacing, lineHeight; // mm y múltiplo (0 = automático)
  final bool bold, italic, underline, flipX, flipY, hidden, locked;
  final String? asset; // nombre del archivo local, nunca Base64

  Map<String, dynamic> toJson() => {
        'id': id, 'type': type, 'x': x, 'y': y, 'w': w, 'h': h, 'rot': rot,
        'opacity': opacity, 'color': color, 'stroke': stroke, 'text': text,
        'fontSize': fontSize, 'align': align, 'bold': bold, 'italic': italic,
        'underline': underline, 'flipX': flipX, 'flipY': flipY,
        'hidden': hidden, 'locked': locked, 'asset': asset, 'name': name,
        'group': group,
        'shadow': shadow, 'shadowBlur': shadowBlur,
        'shadowColor': shadowColor, 'glow': glow, 'glowColor': glowColor,
        'outline': outline, 'outlineColor': outlineColor, 'depth': depth,
        'hollow': hollow,
        'strike': strike, 'upper': upper, 'radial': radial,
        'angle': angle,
        'color2': color2, 'cropL': cropL, 'cropT': cropT,
        'cropR': cropR, 'cropB': cropB, 'mask': mask,
        'font': font, 'letterSpacing': letterSpacing,
        'lineHeight': lineHeight,
      };

  factory El.fromJson(Map<String, dynamic> j) {
    double d(String k) => (j[k] as num).toDouble();
    return El(
      id: j['id'] as String, type: j['type'] as String,
      x: d('x'), y: d('y'), w: d('w'), h: d('h'), rot: d('rot'),
      opacity: d('opacity'), color: j['color'] as int, stroke: d('stroke'),
      text: j['text'] as String, fontSize: d('fontSize'),
      align: j['align'] as int, bold: j['bold'] as bool,
      italic: j['italic'] as bool, underline: j['underline'] as bool,
      flipX: j['flipX'] as bool, flipY: j['flipY'] as bool,
      hidden: j['hidden'] as bool, locked: j['locked'] as bool,
      asset: j['asset'] as String?, name: j['name'] as String,
      // Ausentes en diseños guardados antes de la Etapa 2.
      group: j['group'] as String? ?? '',
      shadow: (j['shadow'] as num?)?.toDouble() ?? 0,
      shadowBlur: (j['shadowBlur'] as num?)?.toDouble() ?? 1,
      shadowColor: j['shadowColor'] as int? ?? 0x99000000,
      glow: (j['glow'] as num?)?.toDouble() ?? 0,
      glowColor: j['glowColor'] as int? ?? 0xFF00E5FF,
      outline: (j['outline'] as num?)?.toDouble() ?? 0,
      outlineColor: j['outlineColor'] as int? ?? 0xFF000000,
      depth: (j['depth'] as num?)?.toDouble() ?? 0,
      hollow: j['hollow'] as bool? ?? false,
      strike: j['strike'] as bool? ?? false,
      upper: j['upper'] as bool? ?? false,
      radial: j['radial'] as bool? ?? false,
      angle: (j['angle'] as num?)?.toDouble() ?? 45,
      color2: j['color2'] as int? ?? 0,
      cropL: (j['cropL'] as num?)?.toDouble() ?? 0,
      cropT: (j['cropT'] as num?)?.toDouble() ?? 0,
      cropR: (j['cropR'] as num?)?.toDouble() ?? 0,
      cropB: (j['cropB'] as num?)?.toDouble() ?? 0,
      mask: j['mask'] as String? ?? '',
      font: j['font'] as String? ?? '',
      letterSpacing: (j['letterSpacing'] as num?)?.toDouble() ?? 0,
      lineHeight: (j['lineHeight'] as num?)?.toDouble() ?? 0,
    );
  }

  El copy(Map<String, dynamic> patch) => El.fromJson({...toJson(), ...patch});
}

/// Cara (PanelId.name) -> elementos, del fondo al frente.
typedef Design = Map<String, List<El>>;

Map<String, dynamic> designToJson(Design d) => {
      for (final e in d.entries) e.key: [for (final el in e.value) el.toJson()]
    };

Design designFromJson(Map<String, dynamic> j) => {
      for (final e in j.entries)
        e.key: [
          for (final el in e.value as List)
            El.fromJson(el as Map<String, dynamic>)
        ]
    };

/// Deshacer/rehacer. Cambios seguidos con la misma [tag] cuentan como uno.
class History<T> {
  History(this.value);
  T value;
  final _undo = <T>[], _redo = <T>[];
  String? _tag;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void apply(T next, [String? tag]) {
    if (tag == null || tag != _tag) {
      _undo.add(value);
      if (_undo.length > 100) _undo.removeAt(0);
    }
    _tag = tag;
    _redo.clear();
    value = next;
  }

  void undo() {
    if (!canUndo) return;
    _redo.add(value);
    value = _undo.removeLast();
    _tag = null;
  }

  void redo() {
    if (!canRedo) return;
    _undo.add(value);
    value = _redo.removeLast();
    _tag = null;
  }
}
