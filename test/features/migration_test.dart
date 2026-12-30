import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/core/database/app_database.dart';
import 'package:likhavat/features/drawing/data/asset_repository.dart';
import 'package:likhavat/features/notes/data/notes_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('notes written with version 0.1 survive the update', () async {
    sqfliteFfiInit();
    final factory = databaseFactoryFfiNoIsolate;
    final folder = await Directory.systemTemp.createTemp('pad_notes');
    final path = '${folder.path}/old.db';
    // The version 1 schema, as shipped.
    final old = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE folders (id TEXT PRIMARY KEY, name TEXT NOT NULL,
              created_at INTEGER NOT NULL)''');
          await db.execute('''
            CREATE TABLE notes (id TEXT PRIMARY KEY,
              folder_id TEXT REFERENCES folders(id) ON DELETE SET NULL,
              type TEXT NOT NULL, title TEXT NOT NULL DEFAULT '',
              content TEXT NOT NULL DEFAULT '',
              plain_text TEXT NOT NULL DEFAULT '',
              color INTEGER NOT NULL DEFAULT 0,
              is_pinned INTEGER NOT NULL DEFAULT 0,
              is_favorite INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
              deleted_at INTEGER)''');
          await db.execute('''
            CREATE TABLE strokes (id TEXT PRIMARY KEY,
              note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
              page INTEGER NOT NULL, seq INTEGER NOT NULL, tool TEXT NOT NULL,
              color INTEGER NOT NULL, width REAL NOT NULL,
              points BLOB NOT NULL)''');
        },
      ),
    );
    await old.insert('notes', {
      'id': 'a',
      'type': 'text',
      'title': 'Keep me',
      'created_at': 1,
      'updated_at': 1,
    });
    await old.close();

    final database = await AppDatabase.open(factory, path);
    final note = await NotesRepository(database).getById('a');
    expect(note!.title, 'Keep me');
    await AssetRepository(database).add('a', File(path).readAsBytesSync());
    await database.close();
    await folder.delete(recursive: true);
  });
}
