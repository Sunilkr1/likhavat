import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import 'json_backup.dart';

/// Whole-app backup: a copy of the database in one file. Restoring merges:
/// notes missing here are added, and where a note exists on both sides the
/// newer edit wins.
class BackupService {
  BackupService(this._database, this._tempFolder);

  /// Parents before children, because of the foreign keys.
  static const _tables = {
    'folders': 'id, name, created_at, color, icon',
    'notes':
        'id, folder_id, type, title, content, plain_text, color, is_pinned, '
        'is_favorite, created_at, updated_at, deleted_at',
    'strokes': 'id, note_id, page, seq, tool, color, width, points',
    'assets': 'id, note_id',
    'asset_chunks': 'asset_id, idx, data',
    'page_images': 'id, note_id, page, seq, asset_id, x, y, width, height',
    'page_blocks':
        'id, note_id, page, seq, type, x, y, width, font_size, color, data',
  };

  final AppDatabase _database;
  final Future<Directory> Function() _tempFolder;

  /// Creates a temporary file; the caller deletes it.
  Future<File> export() async {
    final file = await _newTempFile();
    try {
      await (await AppDatabase.open(_database.factory, file.path)).close();
      await _attached(file, (db) async {
        await db.transaction((txn) async {
          for (final MapEntry(key: table, value: columns) in _tables.entries) {
            await txn.execute(
              'INSERT INTO backup.$table ($columns) '
              'SELECT $columns FROM main.$table',
            );
          }
        });
      });
      return file;
    } catch (_) {
      await _delete(file);
      rethrow;
    }
  }

  /// Returns the number of notes added or updated. Throws [FormatException]
  /// for anything that is not a valid backup, before changing any note.
  Future<int> restore(Stream<List<int>> content) async {
    final file = await _newTempFile();
    try {
      final output = file.openWrite();
      await output.addStream(content);
      await output.close();
      await _prepare(file);
      final count = await _attached(file, _merge);
      if (count > 0) _database.notifyChanged();
      return count;
    } finally {
      await _delete(file);
    }
  }

  /// Leaves [file] as a database with the current schema.
  Future<void> _prepare(File file) async {
    final reader = await file.open();
    final head = String.fromCharCodes(await reader.read(16));
    await reader.close();
    if (head.startsWith('{')) {
      // Backups made before photos existed.
      final json = await file.readAsBytes();
      await file.delete();
      await convertJsonBackup(json, _database.factory, file.path);
      return;
    }
    if (!head.startsWith('SQLite format 3')) {
      throw const FormatException('Not a Likhavat backup');
    }
    try {
      final raw = await _database.factory.openDatabase(
        file.path,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      final int version;
      final List<Object?> tables;
      try {
        version = await raw.getVersion();
        tables = await raw.rawQuery(
          "SELECT name FROM sqlite_master WHERE name IN ('notes', 'strokes')",
        );
      } finally {
        await raw.close();
      }
      if (tables.length < 2 || version < 1) {
        throw const FormatException('Not a Likhavat backup');
      }
      if (version > AppDatabase.schemaVersion) {
        throw const FormatException('Backup is from a newer app version');
      }
      // Opening it normally upgrades an older schema.
      await (await AppDatabase.open(_database.factory, file.path)).close();
    } on DatabaseException {
      throw const FormatException('The backup file is damaged');
    }
  }

  Future<int> _merge(Database db) => db.transaction((txn) async {
    await txn.execute(
      'INSERT OR IGNORE INTO main.folders (${_tables['folders']}) '
      'SELECT ${_tables['folders']} FROM backup.folders',
    );
    final rows = await txn.rawQuery(
      'SELECT b.id FROM backup.notes b LEFT JOIN main.notes n ON n.id = b.id '
      'WHERE n.id IS NULL OR n.updated_at < b.updated_at',
    );
    for (final row in rows) {
      final id = row['id'];
      // Also removes everything on the old note's pages.
      await txn.rawDelete('DELETE FROM main.notes WHERE id = ?', [id]);
      for (final MapEntry(key: table, value: columns) in _tables.entries) {
        if (table == 'folders') continue;
        final filter = switch (table) {
          'notes' => 'id = ?',
          'asset_chunks' =>
            'asset_id IN (SELECT id FROM backup.assets WHERE note_id = ?)',
          _ => 'note_id = ?',
        };
        await txn.rawInsert(
          'INSERT INTO main.$table ($columns) '
          'SELECT $columns FROM backup.$table WHERE $filter',
          [id],
        );
      }
    }
    return rows.length;
  });

  Future<T> _attached<T>(File file, Future<T> Function(Database) action) async {
    final db = _database.db;
    await db.execute('ATTACH DATABASE ? AS backup', [file.path]);
    try {
      return await action(db);
    } finally {
      await db.execute('DETACH DATABASE backup');
    }
  }

  Future<File> _newTempFile() async => File(
    p.join((await _tempFolder()).path, 'backup_${const Uuid().v4()}.db'),
  );

  static Future<void> _delete(File file) async {
    if (file.existsSync()) await file.delete();
  }
}
