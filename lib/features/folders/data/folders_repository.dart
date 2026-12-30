import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/folder.dart';

class FoldersRepository {
  FoldersRepository(this._database);

  final AppDatabase _database;

  Future<List<Folder>> getAll() async {
    final rows = await _database.db.rawQuery('''
      SELECT f.id, f.name, f.color, f.icon, COUNT(n.id) AS note_count
      FROM folders f
      LEFT JOIN notes n ON n.folder_id = f.id AND n.deleted_at IS NULL
      GROUP BY f.id ORDER BY f.name COLLATE NOCASE''');
    return [
      for (final row in rows)
        Folder(
          id: row['id']! as String,
          name: row['name']! as String,
          look: FolderLook(
            color: row['color']! as int,
            icon: row['icon'] as String?,
          ),
          noteCount: row['note_count']! as int,
        ),
    ];
  }

  Future<String> create(
    String name, {
    FolderLook look = const FolderLook(),
  }) async {
    final id = const Uuid().v4();
    await _database.db.insert('folders', {
      'id': id,
      'name': name,
      'color': look.color,
      'icon': look.icon,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    _database.notifyChanged();
    return id;
  }

  Future<void> update(String id, String name, FolderLook look) async {
    await _database.db.update(
      'folders',
      {'name': name, 'color': look.color, 'icon': look.icon},
      where: 'id = ?',
      whereArgs: [id],
    );
    _database.notifyChanged();
  }

  /// Notes inside are kept; the foreign key sets their folder to null.
  Future<void> delete(String id) async {
    await _database.db.delete('folders', where: 'id = ?', whereArgs: [id]);
    _database.notifyChanged();
  }
}
