import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawing/presentation/import_pdf.dart';
import '../../editor/presentation/note_editor_screen.dart';
import '../application/notes_providers.dart';
import '../domain/note.dart';
import '../domain/notes_filter.dart';

/// Creates a note where the user is, e.g. in the open folder, and opens it.
Future<void> createNote(
  BuildContext context,
  WidgetRef ref,
  NoteType type,
) async {
  final repository = ref.read(notesRepositoryProvider);
  final filter = ref.read(notesFilterProvider);
  final note = await repository.create(type, folderId: filter.folderId);
  if (filter.section == NotesSection.favorites) {
    await repository.setFavorite(note.id, true);
  }
  if (context.mounted) {
    await NoteEditorScreen.open(context, note.id, isNew: true);
  }
}

Future<void> createFromPdf(BuildContext context, WidgetRef ref) async {
  final folderId = ref.read(notesFilterProvider).folderId;
  final id = await pickAndImportPdf(context, folderId: folderId);
  if (id != null && context.mounted) await NoteEditorScreen.open(context, id);
}
