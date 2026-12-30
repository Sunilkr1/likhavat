import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../drawing/application/drawing_providers.dart';
import '../../drawing/data/drawing_repository.dart';
import '../../drawing/domain/page_block.dart';
import '../../drawing/domain/page_item.dart';
import '../../drawing/domain/stroke.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/data/notes_repository.dart';
import 'ink_reader.dart';

final pageTextIndexerProvider = Provider(
  (ref) => PageTextIndexer(
    ref.watch(notesRepositoryProvider),
    ref.watch(drawingRepositoryProvider),
    ref.watch(inkReaderProvider),
  ),
);

/// Keeps the searchable text of handwriting notes up to date.
class PageTextIndexer {
  PageTextIndexer(this._notes, this._drawings, this._reader);

  final NotesRepository _notes;
  final DrawingRepository _drawings;
  final InkReader _reader;

  /// Notes are read one after another, so closing several quickly does not
  /// slow the tablet down.
  Future<void> _queue = Future.value();

  /// Typed text is always included, handwriting only when [readInk] is set
  /// and its languages are on the tablet. Problems are logged, not thrown:
  /// search is a convenience.
  Future<void> index(
    String noteId, {
    required int pageCount,
    required bool readInk,
  }) => _queue = _queue.then((_) async {
    try {
      final languages = [
        if (readInk)
          for (final language in InkLanguage.values)
            if (await _reader.isReady(language)) language,
      ];
      final text = StringBuffer();
      for (var page = 0; page < pageCount; page++) {
        final items = await _drawings.getPage(noteId, page);
        items.map(_typedText).nonNulls.forEach(text.writeln);
        final ink = items.whereType<Stroke>();
        if (ink.isEmpty) continue;
        for (final language in languages) {
          text.writeln(await _reader.read(ink, language));
        }
      }
      await _notes.setSearchText(noteId, text.toString());
    } on Exception catch (error) {
      debugPrint('Indexing failed: $error');
    }
  });

  static String? _typedText(PageItem item) => switch (item) {
    PageText(:final text) => text,
    PageSticker(isLabel: true, :final text) => text,
    PageTable(:final rows) => rows.map((row) => row.join(' ')).join('\n'),
    _ => null,
  };
}
