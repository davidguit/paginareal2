import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../font_catalog.dart';
import '../text_layout.dart';

/// Biblioteca de fuentes. Devuelve la familia elegida o null.
Future<String?> pickFont(BuildContext context, String current) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 500),
      builder: (_) => _FontPicker(current),
    );

class _FontPicker extends StatefulWidget {
  const _FontPicker(this.current);
  final String current;
  @override
  State<_FontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends State<_FontPicker> {
  String _query = '', _category = 'Todas';
  List<String> _favorites = [], _recent = [];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _favorites = p.getStringList('fonts_favorite') ?? [];
        _recent = p.getStringList('fonts_recent') ?? [];
      });
    });
  }

  Future<void> _save(String key, List<String> value) async =>
      (await SharedPreferences.getInstance()).setStringList(key, value);

  List<String> get _list {
    final included = {for (final v in fontCatalog.values) ...v, ''};
    final base = switch (_category) {
      'Todas' => fonts.keys.toList(),
      'Favoritas' => _favorites,
      'Recientes' => _recent,
      'Importadas' =>
        fonts.keys.where((f) => !included.contains(f)).toList(),
      _ => fontCatalog[_category]!,
    };
    return base
        .where((f) =>
            fonts.containsKey(f) &&
            (f.isEmpty ? 'sistema' : f.toLowerCase())
                .contains(_query.toLowerCase()))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.65,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search), labelText: 'Buscar fuente'),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final c in [
                'Todas',
                'Favoritas',
                'Recientes',
                ...fontCatalog.keys,
                'Importadas'
              ])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                      label: Text(c),
                      selected: c == _category,
                      onSelected: (_) => setState(() => _category = c)),
                ),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (context, i) {
                final f = list[i];
                final favorite = _favorites.contains(f);
                return ListTile(
                  selected: f == widget.current,
                  title: Text(f.isEmpty ? 'Sistema' : f,
                      style: TextStyle(
                          fontFamily: f.isEmpty ? null : f, fontSize: 22)),
                  trailing: IconButton(
                    tooltip: 'Favorita',
                    icon: Icon(favorite ? Icons.star : Icons.star_border),
                    onPressed: () {
                      setState(() => _favorites = favorite
                          ? [..._favorites.where((x) => x != f)]
                          : [f, ..._favorites]);
                      _save('fonts_favorite', _favorites);
                    },
                  ),
                  onTap: () {
                    _save('fonts_recent',
                        [f, ..._recent.where((x) => x != f)].take(10).toList());
                    Navigator.pop(context, f);
                  },
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
