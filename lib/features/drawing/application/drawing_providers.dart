import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../notes/application/notes_providers.dart';
import '../data/asset_repository.dart';
import '../data/drawing_repository.dart';
import '../domain/drawing_document.dart';
import '../domain/page_item.dart';

final drawingRepositoryProvider = Provider(
  (ref) => DrawingRepository(ref.watch(appDatabaseProvider)),
);

final assetRepositoryProvider = Provider(
  (ref) => AssetRepository(ref.watch(appDatabaseProvider)),
);

typedef PagePreview = ({PageSetup setup, List<PageItem> items});

/// One page for a miniature. The edit time is part of the key, so a miniature
/// reloads only when that note changed.
final pagePreviewProvider = FutureProvider.autoDispose
    .family<PagePreview, ({String noteId, int page, DateTime updatedAt})>((
      ref,
      key,
    ) async {
      final drawings = ref.watch(drawingRepositoryProvider);
      final note = await ref.watch(notesRepositoryProvider).getById(key.noteId);
      final pages = DrawingDocument.decode(note?.content ?? '').pages;
      return (
        setup: pages.elementAtOrNull(key.page) ?? const PageSetup(),
        items: await drawings.getPage(key.noteId, key.page),
      );
    });
