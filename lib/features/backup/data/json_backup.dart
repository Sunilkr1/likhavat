import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../drawing/domain/stroke.dart';
import '../../notes/domain/note.dart';

/// Writes a JSON backup from app version 0.1 into a new database at [path].
Future<void> convertJsonBackup(
  Uint8List json,
  DatabaseFactory factory,
  String path,
) async {
  final rows = await compute(_decode, json);
  final target = await AppDatabase.open(factory, path);
  try {
    final batch = target.db.batch();
    for (final (table, row) in rows) {
      batch.insert(table, row);
    }
    await batch.commit(noResult: true);
  } on DatabaseException {
    throw const FormatException('The backup file is damaged');
  } finally {
    await target.close();
  }
}

List<(String, Map<String, Object?>)> _decode(Uint8List bytes) {
  try {
    final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    if (json['format'] != 'pad_notes_backup' || json['version'] != 1) {
      throw const FormatException('Not a Likhavat backup');
    }
    return [
      for (final raw in json['folders'] as List)
        (
          'folders',
          {
            'id': raw['id'] as String,
            'name': raw['name'] as String,
            'created_at': raw['created_at'] as int,
          },
        ),
      // The round trip through the models validates every field.
      for (final raw in json['notes'] as List)
        ('notes', Note.fromMap(raw as Map<String, dynamic>).toMap()),
      for (final raw in json['strokes'] as List)
        (
          'strokes',
          Stroke.fromMap({
            ...raw as Map<String, dynamic>,
            'points': base64Decode(raw['points'] as String),
          }).toMap(noteId: raw['note_id'] as String, page: raw['page'] as int),
        ),
    ];
  } on FormatException {
    rethrow;
  } catch (_) {
    // Missing or mistyped fields surface as TypeError/ArgumentError.
    throw const FormatException('The backup file is damaged');
  }
}
