import 'dart:convert';

import 'package:flutter/foundation.dart';

@immutable
class ChecklistItem {
  const ChecklistItem({required this.text, this.done = false});
  final String text;
  final bool done;
}

abstract final class Checklist {
  static List<ChecklistItem> decode(String content) {
    if (content.isEmpty) return const [];
    return [
      for (final item in jsonDecode(content) as List)
        ChecklistItem(text: item['t'] as String, done: item['d'] as bool),
    ];
  }

  static String encode(Iterable<ChecklistItem> items) => jsonEncode([
    for (final item in items) {'t': item.text, 'd': item.done},
  ]);

  static String toPlainText(Iterable<ChecklistItem> items) =>
      items.map((i) => '${i.done ? '☑' : '☐'} ${i.text}').join('\n');
}
