import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/note.dart';
import '../domain/notes_filter.dart';

class NotesRepository {
  NotesRepository(this._database, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  static const trashRetention = Duration(days: 30);
  static const _previewLength = 300;

  final AppDatabase _database;
  final DateTime Function() _now;

  Future<List<Note>> find(
    NotesFilter filter, {
    NotesSort sort = NotesSort.updated,
  }) async {
    final where = <String>[
      filter.section == NotesSection.trash
          ? 'deleted_at IS NOT NULL'
          : 'deleted_at IS NULL',
    ];
    final args = <Object?>[];
    if (filter.section == NotesSection.favorites) where.add('is_favorite = 1');
    if (filter.section == NotesSection.folder) {
      where.add('folder_id = ?');
      args.add(filter.folderId);
    }
    final words = filter.query.trim().split(RegExp(r'\s+'));
    for (final word in words.where((w) => w.isNotEmpty)) {
      final escaped = word.replaceAllMapped(
        RegExp(r'[\\%_]'),
        (m) => '\\${m[0]}',
      );
      where.add(r"(title LIKE ? ESCAPE '\' OR plain_text LIKE ? ESCAPE '\')");
      args.addAll(['%$escaped%', '%$escaped%']);
    }
    final rows = await _database.db.query(
      'notes',
      // `content` is deliberately left out to keep lists light.
      columns: [
        'id',
        'folder_id',
        'type',
        'title',
        'substr(plain_text, 1, $_previewLength) AS plain_text',
        'color',
        'is_pinned',
        'is_favorite',
        'created_at',
        'updated_at',
        'deleted_at',
      ],
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: filter.section == NotesSection.trash
          ? 'deleted_at DESC'
          : 'is_pinned DESC, ${sort.orderBy}',
    );
    return rows.map(Note.fromMap).toList();
  }

  Future<Note?> getById(String id) async {
    final rows = await _database.db.query(
      'notes',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : Note.fromMap(rows.single);
  }

  Future<Note> create(NoteType type, {String? folderId}) async {
    final now = _now();
    final note = Note(
      id: const Uuid().v4(),
      type: type,
      folderId: folderId,
      createdAt: now,
      updatedAt: now,
    );
    await _database.db.insert('notes', note.toMap());
    _database.notifyChanged();
    return note;
  }

  Future<void> updateContent(
    String id, {
    required String title,
    required String content,
    required String plainText,
  }) => _update(id, {
    'title': title,
    'content': content,
    'plain_text': plainText,
    'updated_at': _now().millisecondsSinceEpoch,
  });

  // Organising a note does not count as editing it, so updated_at is untouched.
  /// Text found by search; does not count as an edit.
  Future<void> setSearchText(String id, String text) =>
      _update(id, {'plain_text': text});

  Future<void> setPinned(String id, bool value) =>
      _update(id, {'is_pinned': value ? 1 : 0});

  Future<void> setFavorite(String id, bool value) =>
      _update(id, {'is_favorite': value ? 1 : 0});

  Future<void> setColor(String id, int color) => _update(id, {'color': color});

  Future<void> moveToFolder(String id, String? folderId) =>
      _update(id, {'folder_id': folderId});

  Future<void> moveToTrash(String id) =>
      _update(id, {'deleted_at': _now().millisecondsSinceEpoch});

  Future<void> restore(String id) => _update(id, {'deleted_at': null});

  Future<void> deleteForever(String id) async {
    await _database.db.delete('notes', where: 'id = ?', whereArgs: [id]);
    _database.notifyChanged();
  }

  Future<void> emptyTrash() async {
    await _database.db.delete('notes', where: 'deleted_at IS NOT NULL');
    _database.notifyChanged();
  }

  Future<int> purgeExpiredTrash() async {
    final limit = _now().subtract(trashRetention).millisecondsSinceEpoch;
    final count = await _database.db.delete(
      'notes',
      where: 'deleted_at < ?',
      whereArgs: [limit],
    );
    if (count > 0) _database.notifyChanged();
    return count;
  }

  Future<void> _update(String id, Map<String, Object?> values) async {
    await _database.db.update(
      'notes',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
    _database.notifyChanged();
  }
}
