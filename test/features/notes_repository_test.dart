import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/core/database/app_database.dart';
import 'package:likhavat/features/folders/data/folders_repository.dart';
import 'package:likhavat/features/notes/data/notes_repository.dart';
import 'package:likhavat/features/notes/domain/note.dart';
import 'package:likhavat/features/notes/domain/notes_filter.dart';

import '../support/test_database.dart';

void main() {
  late AppDatabase database;
  late NotesRepository notes;
  var now = DateTime(2026);

  setUp(() async {
    now = DateTime(2026);
    database = await openTestDatabase();
    notes = NotesRepository(database, clock: () => now);
  });
  tearDown(() => database.close());

  Future<Note> add(String title, {String body = '', String? folderId}) async {
    final note = await notes.create(NoteType.text, folderId: folderId);
    await notes.updateContent(
      note.id,
      title: title,
      content: body,
      plainText: body,
    );
    return note;
  }

  Future<List<String>> titles(NotesFilter filter) async =>
      (await notes.find(filter)).map((n) => n.title).toList();

  test('search needs every word and treats % and _ literally', () async {
    await add('Budget', body: 'save 50% this month');
    await add('Budget', body: 'save 500 this month');
    await add('हिंदी नोट', body: 'दूध लाना है');
    expect(
      await notes.find(const NotesFilter(query: 'budget 50%')),
      hasLength(1),
    );
    expect(await notes.find(const NotesFilter(query: '_')), isEmpty);
    expect(await titles(const NotesFilter(query: 'दूध')), ['हिंदी नोट']);
  });

  test('pinned notes come first, then latest edit', () async {
    final a = await add('a');
    now = now.add(const Duration(hours: 1));
    await add('b');
    expect(await titles(const NotesFilter()), ['b', 'a']);
    await notes.setPinned(a.id, true);
    expect(await titles(const NotesFilter()), ['a', 'b']);
  });

  test('trash hides, restores and purges only after 30 days', () async {
    const trash = NotesFilter(section: NotesSection.trash);
    final note = await add('a');
    await notes.moveToTrash(note.id);
    expect(await titles(const NotesFilter()), isEmpty);
    expect(await titles(trash), ['a']);
    await notes.restore(note.id);
    expect(await titles(const NotesFilter()), ['a']);

    await notes.moveToTrash(note.id);
    now = now.add(const Duration(days: 29));
    expect(await notes.purgeExpiredTrash(), 0);
    now = now.add(const Duration(days: 2));
    expect(await notes.purgeExpiredTrash(), 1);
    expect(await notes.getById(note.id), isNull);
  });

  test('deleting a folder keeps its notes', () async {
    final folders = FoldersRepository(database);
    final id = await folders.create('Study');
    await add('a', folderId: id);
    expect((await folders.getAll()).single.noteCount, 1);
    await folders.delete(id);
    expect(await titles(const NotesFilter()), ['a']);
  });
}
