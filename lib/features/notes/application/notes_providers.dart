import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../settings/application/settings_controller.dart';
import '../data/notes_repository.dart';
import '../domain/note.dart';
import '../domain/notes_filter.dart';

final notesRepositoryProvider = Provider(
  (ref) => NotesRepository(ref.watch(appDatabaseProvider)),
);

final notesFilterProvider =
    NotifierProvider<NotesFilterController, NotesFilter>(
      NotesFilterController.new,
    );

class NotesFilterController extends Notifier<NotesFilter> {
  @override
  NotesFilter build() => const NotesFilter();

  void showSection(NotesSection section, {String? folderId}) => state =
      NotesFilter(section: section, folderId: folderId, query: state.query);

  void search(String query) => state = state.withQuery(query);
}

final notesListProvider = FutureProvider<List<Note>>((ref) {
  ref.watch(dataRevisionProvider);
  final sort = ref.watch(settingsProvider.select((s) => s.sort));
  return ref
      .watch(notesRepositoryProvider)
      .find(ref.watch(notesFilterProvider), sort: sort);
});
