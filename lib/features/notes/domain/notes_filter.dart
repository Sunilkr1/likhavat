import 'package:flutter/foundation.dart';

enum NotesSection { all, favorites, folder, trash }

enum NotesSort {
  updated('Last edited', 'updated_at DESC'),
  created('Date created', 'created_at DESC'),
  title('Title', 'title COLLATE NOCASE ASC, updated_at DESC');

  const NotesSort(this.label, this.orderBy);
  final String label;
  final String orderBy;
}

@immutable
class NotesFilter {
  const NotesFilter({
    this.section = NotesSection.all,
    this.folderId,
    this.query = '',
  });

  final NotesSection section;

  /// Only set when [section] is [NotesSection.folder].
  final String? folderId;
  final String query;

  NotesFilter withQuery(String query) =>
      NotesFilter(section: section, folderId: folderId, query: query);
}
