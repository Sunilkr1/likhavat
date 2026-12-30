import 'dart:math' as math;
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';

/// Pictures that belong to a note. They live in the database, so deleting,
/// restoring and backing up a note always includes them.
class AssetRepository {
  AssetRepository(this._database);

  /// Android cannot read rows over 2 MB, so files are stored in pieces.
  static const _chunkSize = 1024 * 1024;

  final AppDatabase _database;

  Future<String> add(String noteId, Uint8List bytes) async {
    final id = const Uuid().v4();
    await _database.db.transaction((txn) async {
      await txn.insert('assets', {'id': id, 'note_id': noteId});
      for (var i = 0; i * _chunkSize < bytes.length; i++) {
        final start = i * _chunkSize;
        final end = math.min(start + _chunkSize, bytes.length);
        await txn.insert('asset_chunks', {
          'asset_id': id,
          'idx': i,
          'data': Uint8List.sublistView(bytes, start, end),
        });
      }
    });
    return id;
  }

  Future<Uint8List> read(String id) async {
    final result = BytesBuilder(copy: false);
    for (var i = 0; ; i++) {
      final rows = await _database.db.query(
        'asset_chunks',
        columns: ['data'],
        where: 'asset_id = ? AND idx = ?',
        whereArgs: [id, i],
      );
      if (rows.isEmpty) break;
      result.add(rows.single['data']! as Uint8List);
    }
    if (result.isEmpty) throw StateError('Missing picture $id');
    return result.takeBytes();
  }

  /// Drops pictures no page uses any more. Only call when a note is closed:
  /// while it is open, undo may still need them.
  Future<void> deleteUnused(String noteId, Set<String> backgroundIds) async {
    final rows = await _database.db.rawQuery(
      'SELECT id FROM assets WHERE note_id = ? '
      'AND id NOT IN (SELECT asset_id FROM page_images)',
      [noteId],
    );
    final batch = _database.db.batch();
    for (final row in rows) {
      if (backgroundIds.contains(row['id'])) continue;
      batch.delete('assets', where: 'id = ?', whereArgs: [row['id']]);
    }
    await batch.commit(noResult: true);
  }
}
