import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

/// Owns the SQLite connection, schema and the "something changed" signal that
/// list providers listen to.
class AppDatabase {
  AppDatabase._(this.db, this.factory);

  static const schemaVersion = 2;

  final Database db;
  final DatabaseFactory factory;

  /// Incremented after every committed write.
  final ValueNotifier<int> revision = ValueNotifier(0);

  static Future<AppDatabase> open(DatabaseFactory factory, String path) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await _createV1(db);
          await _upgradeToV2(db);
        },
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) await _upgradeToV2(db);
        },
      ),
    );
    return AppDatabase._(db, factory);
  }

  void notifyChanged() => revision.value++;

  Future<void> close() => db.close();

  static Future<void> _createV1(Database db) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE folders (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          created_at INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE notes (
          id TEXT PRIMARY KEY,
          folder_id TEXT REFERENCES folders(id) ON DELETE SET NULL,
          type TEXT NOT NULL,
          title TEXT NOT NULL DEFAULT '',
          content TEXT NOT NULL DEFAULT '',
          plain_text TEXT NOT NULL DEFAULT '',
          color INTEGER NOT NULL DEFAULT 0,
          is_pinned INTEGER NOT NULL DEFAULT 0,
          is_favorite INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          deleted_at INTEGER
        )''')
      ..execute('CREATE INDEX idx_notes_folder ON notes(folder_id)')
      ..execute('CREATE INDEX idx_notes_deleted ON notes(deleted_at)')
      // One row per stroke: saves stay incremental and no row can approach
      // Android's 2 MB CursorWindow limit.
      ..execute('''
        CREATE TABLE strokes (
          id TEXT PRIMARY KEY,
          note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
          page INTEGER NOT NULL,
          seq INTEGER NOT NULL,
          tool TEXT NOT NULL,
          color INTEGER NOT NULL,
          width REAL NOT NULL,
          points BLOB NOT NULL
        )''')
      ..execute('CREATE INDEX idx_strokes_page ON strokes(note_id, page, seq)');
    await batch.commit(noResult: true);
  }

  /// Version 2: photos, imported PDF pages, typed text, tables and
  /// folder designs.
  static Future<void> _upgradeToV2(Database db) async {
    final batch = db.batch()
      ..execute(
        'ALTER TABLE folders ADD COLUMN color INTEGER NOT NULL DEFAULT 1',
      )
      ..execute('ALTER TABLE folders ADD COLUMN icon TEXT')
      ..execute('''
        CREATE TABLE assets (
          id TEXT PRIMARY KEY,
          note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE
        )''')
      ..execute('CREATE INDEX idx_assets_note ON assets(note_id)')
      ..execute('''
        CREATE TABLE asset_chunks (
          asset_id TEXT NOT NULL REFERENCES assets(id) ON DELETE CASCADE,
          idx INTEGER NOT NULL,
          data BLOB NOT NULL,
          PRIMARY KEY (asset_id, idx)
        )''')
      ..execute('''
        CREATE TABLE page_images (
          id TEXT PRIMARY KEY,
          note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
          page INTEGER NOT NULL,
          seq INTEGER NOT NULL,
          asset_id TEXT NOT NULL REFERENCES assets(id) ON DELETE CASCADE,
          x REAL NOT NULL,
          y REAL NOT NULL,
          width REAL NOT NULL,
          height REAL NOT NULL
        )''')
      ..execute('''
        CREATE TABLE page_blocks (
          id TEXT PRIMARY KEY,
          note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
          page INTEGER NOT NULL,
          seq INTEGER NOT NULL,
          type TEXT NOT NULL,
          x REAL NOT NULL,
          y REAL NOT NULL,
          width REAL NOT NULL,
          font_size REAL NOT NULL,
          color INTEGER NOT NULL,
          data TEXT NOT NULL
        )''')
      ..execute('CREATE INDEX idx_blocks_page ON page_blocks(note_id, page)')
      ..execute('CREATE INDEX idx_images_page ON page_images(note_id, page)')
      ..execute('CREATE INDEX idx_images_asset ON page_images(asset_id)');
    await batch.commit(noResult: true);
  }
}
