/// Portapapeles y orden de capas. Dart puro.
library;

import 'design.dart';

/// Copias con ids nuevos; los grupos siguen siendo grupos (nuevos).
List<El> cloneItems(List<El> items, String Function() newId,
    {double offset = 4}) {
  final groups = <String, String>{};
  return [
    for (final e in items)
      e.copy({
        'id': newId(),
        'x': e.x + offset,
        'y': e.y + offset,
        'locked': false,
        'group': e.group.isEmpty ? '' : groups.putIfAbsent(e.group, newId),
      })
  ];
}

enum Order { front, forward, backward, back }

/// La lista va del fondo al frente.
List<El> reorder(List<El> items, Set<String> ids, Order order) {
  bool sel(El e) => ids.contains(e.id);
  final rest = [...items.where((e) => !sel(e))];
  final moved = [...items.where(sel)];
  if (order == Order.front) return [...rest, ...moved];
  if (order == Order.back) return [...moved, ...rest];
  final list = [...items];
  final up = order == Order.forward;
  for (var n = 0; n < list.length - 1; n++) {
    final i = up ? list.length - 2 - n : n + 1;
    final j = up ? i + 1 : i - 1;
    if (sel(list[i]) && !sel(list[j])) {
      final t = list[i];
      list[i] = list[j];
      list[j] = t;
    }
  }
  return list;
}
