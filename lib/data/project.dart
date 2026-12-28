class Project {
  const Project({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.depth,
    required this.updatedAt,
    this.isTemplate = false,
    double? glue,
    double? tuck,
    double? dust,
  })  : glue = glue ?? (depth < 15 ? depth : 15),
        tuck = tuck ?? (depth < 15 ? depth : 15),
        dust = dust ??
            (depth * 0.6 < width / 2 ? depth * 0.6 : width / 2);

  final String id, name;
  final double width, height, depth;
  final double glue, tuck, dust;
  final DateTime updatedAt;
  final bool isTemplate;

  Project copyWith({
    String? id,
    String? name,
    double? width,
    double? height,
    double? depth,
    double? glue,
    double? tuck,
    double? dust,
    bool? isTemplate,
  }) =>
      Project(
        id: id ?? this.id,
        name: name ?? this.name,
        width: width ?? this.width,
        height: height ?? this.height,
        depth: depth ?? this.depth,
        glue: glue ?? this.glue,
        tuck: tuck ?? this.tuck,
        dust: dust ?? this.dust,
        updatedAt: DateTime.now(),
        isTemplate: isTemplate ?? this.isTemplate,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'w': width,
        'h': height,
        'd': depth,
        'glue': glue,
        'tuck': tuck,
        'dust': dust,
        'at': updatedAt.toIso8601String(),
        'tpl': isTemplate,
      };

  factory Project.fromJson(Map<String, dynamic> j) => Project(
        id: j['id'] as String,
        name: j['name'] as String,
        width: (j['w'] as num).toDouble(),
        height: (j['h'] as num).toDouble(),
        depth: (j['d'] as num).toDouble(),
        glue: (j['glue'] as num?)?.toDouble(),
        tuck: (j['tuck'] as num?)?.toDouble(),
        dust: (j['dust'] as num?)?.toDouble(),
        updatedAt: DateTime.parse(j['at'] as String),
        isTemplate: j['tpl'] as bool? ?? false,
      );
}