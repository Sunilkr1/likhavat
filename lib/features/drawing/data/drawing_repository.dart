import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/drawing_document.dart';
import '../domain/page_block.dart';
import '../domain/page_image.dart';
import '../domain/page_item.dart';
import '../domain/stroke.dart';

class DrawingRepository {
  DrawingRepository(this._database);

  static const _itemTables = ['strokes', 'page_images', 'page_blocks'];

  final AppDatabase _database;

  /// Everything on a page, in paint order.
  Future<List<PageItem>> getPage(String noteId, int page) async {
    Future<List<Map<String, Object?>>> rows(String table) => _database.db.query(
      table,
      where: 'note_id = ? AND page = ?',
      whereArgs: [noteId, page],
    );
    return [
      ...(await rows('strokes')).map(Stroke.fromMap),
      ...(await rows('page_images')).map(PageImage.fromMap),
      ...(await rows('page_blocks')).map(PageBlock.fromMap),
    ]..sort((a, b) => a.seq.compareTo(b.seq));
  }

  Future<void> saveChanges(
    String noteId,
    int page, {
    required Iterable<PageItem> added,
    required Iterable<String> removedIds,
  }) => _write((txn) async {
    final batch = txn.batch();
    for (final id in removedIds) {
      for (final table in _itemTables) {
        batch.delete(table, where: 'id = ?', whereArgs: [id]);
      }
    }
    for (final item in added) {
      final (table, row) = switch (item) {
        Stroke() => ('strokes', item.toMap(noteId: noteId, page: page)),
        PageImage() => ('page_images', item.toMap(noteId: noteId, page: page)),
        PageBlock() => ('page_blocks', item.toMap(noteId: noteId, page: page)),
        _ => throw ArgumentError('Unknown page item $item'),
      };
      batch.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    batch.update(
      'notes',
      {'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [noteId],
    );
    await batch.commit(noResult: true);
  });

  // Page moves and deletions store the new page setup in the same transaction,
  // so items and page setup can never disagree.

  Future<void> deletePage(String noteId, int page, DrawingDocument updated) =>
      _write((txn) async {
        for (final table in _itemTables) {
          await txn.delete(
            table,
            where: 'note_id = ? AND page = ?',
            whereArgs: [noteId, page],
          );
          await txn.rawUpdate(
            'UPDATE $table SET page = page - 1 WHERE note_id = ? AND page > ?',
            [noteId, page],
          );
        }
        await _saveDocument(txn, noteId, updated);
      });

  Future<void> movePage(
    String noteId,
    int from,
    int to,
    DrawingDocument updated,
  ) => _write((txn) async {
    final (low, high, shift) = from < to ? (from, to, -1) : (to, from, 1);
    for (final table in _itemTables) {
      await txn.rawUpdate(
        'UPDATE $table SET page = CASE WHEN page = ? THEN ? ELSE page + ? END '
        'WHERE note_id = ? AND page BETWEEN ? AND ?',
        [from, to, shift, noteId, low, high],
      );
    }
    await _saveDocument(txn, noteId, updated);
  });

  Future<bool> hasContent(String noteId) async {
    for (final table in _itemTables) {
      final rows = await _database.db.query(
        table,
        columns: ['id'],
        where: 'note_id = ?',
        whereArgs: [noteId],
        limit: 1,
      );
      if (rows.isNotEmpty) return true;
    }
    return false;
  }

  Future<void> _write(Future<void> Function(Transaction) action) async {
    await _database.db.transaction(action);
    _database.notifyChanged();
  }

  static Future<void> _saveDocument(
    Transaction txn,
    String noteId,
    DrawingDocument document,
  ) => txn.update(
    'notes',
    {
      'content': document.encode(),
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    },
    where: 'id = ?',
    whereArgs: [noteId],
  );
}
