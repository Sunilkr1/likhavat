import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/dialogs.dart';
import '../../drawing/application/drawing_providers.dart';
import '../../drawing/presentation/page_layers.dart';
import '../../editor/application/markdown_controller.dart';
import '../../editor/presentation/note_editor_screen.dart';
import '../domain/note.dart';
import 'note_actions.dart';

/// A note as a small notebook: coloured cover, spine and its first page.
class NoteCard extends StatelessWidget {
  const NoteCard({required this.note, super.key});
  final Note note;

  static const _coverShape = BorderRadius.horizontal(
    left: Radius.circular(6),
    right: Radius.circular(16),
  );

  /// Notes without a chosen colour are told apart by their type.
  Color get _coverColor =>
      NotePalette.colors.elementAtOrNull(note.color)?.$2 ??
      switch (note.type) {
        NoteType.drawing => brandColor,
        NoteType.text => brandAccent,
        NoteType.checklist => const Color(0xFF2E9E6B),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Material(
            color: _coverColor,
            elevation: 3,
            shadowColor: Colors.black54,
            borderRadius: _coverShape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => note.isDeleted
                  ? showMessage(context, 'Restore this note to open it')
                  : NoteEditorScreen.open(context, note.id),
              child: Stack(
                children: [
                  const Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 12,
                    child: ColoredBox(color: Color(0x2B000000)),
                  ),
                  Positioned.fill(
                    left: 26,
                    top: 16,
                    right: 14,
                    child: _FirstPage(note: note),
                  ),
                  if (note.isPinned || note.isFavorite)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Row(
                          children: [
                            if (note.isPinned)
                              const Icon(Icons.push_pin, size: 16),
                            if (note.isFavorite)
                              const Icon(
                                Icons.star,
                                size: 16,
                                color: Color(0xFFFF9500),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.title.isEmpty ? note.type.label : note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    DateFormat('d MMM, h:mm a').format(note.updatedAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            NoteActionsButton(note: note),
          ],
        ),
      ],
    );
  }
}

class _FirstPage extends StatelessWidget {
  const _FirstPage({required this.note});
  final Note note;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
    child: note.type == NoteType.drawing
        ? NoteThumbnail(note: note)
        : Container(
            color: const Color(0xFFFDFDFB),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Text.rich(
              markdownSpan(
                note.plainText,
                Theme.of(context).textTheme.bodyMedium!
                    .copyWith(color: const Color(0xFF2C2C2E)),
              ),
              overflow: TextOverflow.fade,
            ),
          ),
  );
}

/// First page of a handwriting note.
class NoteThumbnail extends ConsumerWidget {
  const NoteThumbnail({required this.note, super.key});
  final Note note;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageMiniature(
    assets: ref.watch(assetRepositoryProvider),
    page: ref
        .watch(
          pagePreviewProvider((
            noteId: note.id,
            page: 0,
            updatedAt: note.updatedAt,
          )),
        )
        .value,
  );
}
