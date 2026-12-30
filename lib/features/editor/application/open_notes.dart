import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/domain/note.dart';

/// Ids of the notes shown as tabs, for as long as the app runs.
final openNoteIdsProvider = NotifierProvider<OpenNotes, List<String>>(
  OpenNotes.new,
);

class OpenNotes extends Notifier<List<String>> {
  static const _most = 6;

  @override
  List<String> build() => const [];

  void open(String id) {
    if (state.contains(id)) return;
    final all = [...state, id];
    state = all.length > _most ? all.sublist(1) : all;
  }

  void close(String id) => state = [
    for (final other in state)
      if (other != id) other,
  ];
}

/// The open notes that still exist.
final openNotesProvider = FutureProvider<List<Note>>((ref) async {
  ref.watch(dataRevisionProvider);
  final repository = ref.watch(notesRepositoryProvider);
  final notes = [
    for (final id in ref.watch(openNoteIdsProvider))
      await repository.getById(id),
  ];
  return [...notes.nonNulls.where((note) => !note.isDeleted)];
});
