import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/features/drawing/data/asset_repository.dart';
import 'package:likhavat/features/drawing/data/drawing_repository.dart';
import 'package:likhavat/features/export/application/note_exporter.dart';
import 'package:likhavat/features/notes/data/notes_repository.dart';
import 'package:likhavat/features/notes/domain/note.dart';

import '../support/test_database.dart';

void main() {
  testWidgets('every note type exports in every format it offers', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final database = await openTestDatabase();
      final notes = NotesRepository(database);
      final exporter = NoteExporter(
        notes,
        DrawingRepository(database),
        AssetRepository(database),
      );
      const magic = {ExportFormat.pdf: '%PDF', ExportFormat.png: '\x89PNG'};
      for (final type in NoteType.values) {
        final note = await notes.create(type);
        if (type != NoteType.drawing) {
          final body = '# हिंदी **bold**\n' * 120;
          await notes.updateContent(
            note.id,
            title: 'a/b: नोट',
            content: body,
            plainText: body,
          );
        }
        for (final format in NoteExporter.formatsFor(type)) {
          final file = await exporter.export(note.id, format);
          expect(file.name, isNot(contains('/')));
          if (magic[format] case final String start) {
            expect(String.fromCharCodes(file.bytes.take(4)), start);
          }
          if (type == NoteType.text && format == ExportFormat.pdf) {
            final raw = String.fromCharCodes(file.bytes);
            final pages = RegExp(r'/Type\s*/Page\b').allMatches(raw).length;
            expect(pages, greaterThan(2));
          }
        }
      }
      await database.close();
    });
  });
}
