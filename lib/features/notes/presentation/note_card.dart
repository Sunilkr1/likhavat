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

  static const _spine = 24.0;
  static const _shape = BorderRadius.horizontal(
    left: Radius.circular(10),
    right: Radius.circular(14),
  );

  /// Notes without a chosen colour are told apart by their type.
  Color get _clothColor =>
      NotePalette.colors.elementAtOrNull(note.color)?.$2 ??
      switch (note.type) {
        NoteType.drawing => const Color(0xFF5B9BF3),
        NoteType.text => const Color(0xFFF29B6B),
        NoteType.checklist => const Color(0xFF5FBF93),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Stack(
            children: [
              // The pages underneath.
              for (final inset in const [0.0, 3.0])
                Positioned.fill(
                  left: 10,
                  top: 8 - inset,
                  right: inset,
                  bottom: inset,
                  child: const _Sheet(),
                ),
              Positioned.fill(
                right: 6,
                bottom: 6,
                child: _cover(context, theme),
              ),
            ],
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

  Widget _cover(BuildContext context, ThemeData theme) => Material(
    color: Colors.white,
    elevation: 3,
    shadowColor: const Color(0x66000000),
    borderRadius: _shape,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => note.isDeleted
          ? showMessage(context, 'Restore this note to open it')
          : NoteEditorScreen.open(context, note.id),
      child: Stack(
        children: [
          Positioned.fill(
            left: _spine,
            child: _FirstPage(note: note),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: _spine,
            child: CustomPaint(painter: _ClothSpine(_clothColor)),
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
                    if (note.isPinned) const Icon(Icons.push_pin, size: 16),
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
  );
}

/// A sheet of the pad below the first page.
class _Sheet extends StatelessWidget {
  const _Sheet();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: Color(0xFFFAFAFB),
      borderRadius: BorderRadius.all(Radius.circular(14)),
      border: Border.fromBorderSide(BorderSide(color: Color(0xFFD9DBE0))),
    ),
  );
}

/// Cloth binding with a row of stitches.
class _ClothSpine extends CustomPainter {
  const _ClothSpine(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = color)
      ..drawRect(
        Rect.fromLTWH(size.width - 2, 0, 2, size.height),
        Paint()..color = const Color(0x33000000),
      );
    final thread = Paint()
      ..color = const Color(0xE6FFFFFF)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var y = 12.0; y < size.height - 12; y += 14) {
      canvas.drawLine(
        Offset(size.width * 0.56, y),
        Offset(size.width * 0.56, y + 7),
        thread,
      );
    }
  }

  @override
  bool shouldRepaint(_ClothSpine oldDelegate) => oldDelegate.color != color;
}

class _FirstPage extends StatelessWidget {
  const _FirstPage({required this.note});
  final Note note;

  @override
  Widget build(BuildContext context) => note.type == NoteType.drawing
      ? NoteThumbnail(note: note)
      : Container(
          color: const Color(0xFFFFFFFF),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Text.rich(
            markdownSpan(
              note.plainText,
              Theme.of(context).textTheme.bodyMedium!
                  .copyWith(color: const Color(0xFF2B2B30)),
            ),
            overflow: TextOverflow.fade,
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
