import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../notes/application/notes_providers.dart';
import '../../notes/data/notes_repository.dart';
import '../../notes/domain/note.dart';
import '../data/asset_repository.dart';
import '../data/pdf_page_renderer.dart';
import '../domain/drawing_document.dart';
import '../domain/paper_style.dart';
import 'drawing_providers.dart';

final pdfImporterProvider = Provider(
  (ref) => PdfImporter(
    ref.watch(notesRepositoryProvider),
    ref.watch(assetRepositoryProvider),
  ),
);

/// Turns a PDF into a handwriting note with one page per PDF page.
class PdfImporter {
  PdfImporter(
    this._notes,
    this._assets, {
    this._renderer = const PdfPageRenderer(),
  });

  // A4 at about 200 dpi.
  static const _maxWidth = 1654;
  static const _maxHeight = 2339;

  final NotesRepository _notes;
  final AssetRepository _assets;
  final PdfPageRenderer _renderer;

  /// Returns the new note's id. Nothing is left behind when it fails.
  Future<String> import(
    String path, {
    required String title,
    String? folderId,
    void Function(int done, int total)? onProgress,
  }) async {
    final total = await _renderer.pageCount(path);
    if (total == 0) throw const FormatException('This PDF has no pages.');
    final note = await _notes.create(NoteType.drawing, folderId: folderId);
    try {
      final pages = <PageSetup>[];
      for (var i = 0; i < total; i++) {
        onProgress?.call(i, total);
        final jpeg = await _renderer.renderPage(
          path,
          i,
          maxWidth: _maxWidth,
          maxHeight: _maxHeight,
        );
        final id = await _assets.add(note.id, jpeg);
        pages.add(PageSetup(paper: PaperStyle.plain, backgroundId: id));
      }
      await _notes.updateContent(
        note.id,
        title: title,
        content: DrawingDocument(pages).encode(),
        plainText: '',
      );
    } catch (_) {
      await _notes.deleteForever(note.id);
      rethrow;
    }
    return note.id;
  }
}
