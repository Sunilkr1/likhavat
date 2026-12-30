import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../editor/presentation/note_editor_screen.dart';
import '../../folders/application/folders_providers.dart';
import '../../folders/presentation/folder_actions.dart';
import '../../folders/presentation/folder_tile.dart';
import '../domain/note.dart';
import 'create_note.dart';
import 'note_card.dart';

/// Top of the home screen: carry on, start something new, folders.
class HomeOverview extends ConsumerWidget {
  const HomeOverview({required this.latest, super.key});

  /// The note edited last, if there is one.
  final Note? latest;

  static const _sideBySide = 720.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(foldersProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final hero = latest == null
                ? const _Welcome()
                : _Continue(note: latest!);
            if (constraints.maxWidth < _sideBySide) {
              return Column(
                spacing: 12,
                children: [
                  SizedBox(height: 180, child: hero),
                  const SizedBox(height: 160, child: _QuickStart()),
                ],
              );
            }
            return SizedBox(
              height: 180,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  Expanded(flex: 3, child: hero),
                  const Expanded(flex: 2, child: _QuickStart()),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(child: SectionTitle('Folders')),
            IconButton(
              tooltip: 'New folder',
              color: Theme.of(context).colorScheme.primary,
              icon: const Icon(Icons.create_new_folder_outlined),
              onPressed: () => createFolder(context, ref),
            ),
          ],
        ),
        if (folders.isEmpty)
          const Text('Make a folder for each subject, with its own picture.')
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 230,
              mainAxisExtent: 104,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
            ),
            itemCount: folders.length,
            itemBuilder: (_, index) => FolderTile(
              key: ValueKey(folders[index].id),
              folder: folders[index],
            ),
          ),
        const Padding(
          padding: EdgeInsets.only(top: 22, bottom: 12),
          child: SectionTitle('Notes'),
        ),
      ],
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: brandColor,
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: onTap, child: child),
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) => const _Hero(
    child: Padding(
      padding: EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          Text(
            'Your first page is waiting',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            'Write by hand, in Hindi or English.',
            style: TextStyle(color: Colors.white, fontSize: 16),
          ),
        ],
      ),
    ),
  );
}

class _Continue extends StatelessWidget {
  const _Continue({required this.note});
  final Note note;

  @override
  Widget build(BuildContext context) => _Hero(
    onTap: () => NoteEditorScreen.open(context, note.id),
    child: Stack(
      children: [
        Positioned(
          right: 28,
          top: 26,
          width: 150,
          height: 212,
          child: Transform.rotate(
            angle: 0.07,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: note.type == NoteType.drawing
                  ? NoteThumbnail(note: note)
                  : const ColoredBox(
                      color: Colors.white,
                      child: Align(
                        alignment: Alignment(0, -0.5),
                        child: Icon(
                          Icons.notes,
                          size: 76,
                          color: Color(0xFFB9B5EA),
                        ),
                      ),
                    ),
            ),
          ),
        ),
        Positioned.fill(
          left: 22,
          right: 196,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Continue where you stopped',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white, fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                note.title.isEmpty ? note.type.label : note.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Open',
                  style: TextStyle(
                    color: brandColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _QuickStart extends ConsumerWidget {
  const _QuickStart();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget tile(String label, IconData icon, Color color, VoidCallback onTap) =>
        Expanded(
          child: Material(
            color: Theme.of(context).colorScheme.surfaceContainer
                .withValues(alpha: 0.66),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: Colors.white.withValues(
                  alpha: Theme.of(context).brightness == Brightness.dark
                      ? 0.14
                      : 0.85,
                ),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  spacing: 12,
                  children: [
                    IconTile(icon, color),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    void create(NoteType type) => createNote(context, ref, type);
    return Column(
      spacing: 10,
      children: [
        for (final row in [
          [
            tile(
              'Write by hand',
              Icons.draw,
              IconTile.blue,
              () => create(NoteType.drawing),
            ),
            tile(
              'Type',
              Icons.keyboard,
              IconTile.orange,
              () => create(NoteType.text),
            ),
          ],
          [
            tile(
              'Make a list',
              Icons.checklist,
              IconTile.green,
              () => create(NoteType.checklist),
            ),
            tile(
              'Open a PDF',
              Icons.picture_as_pdf,
              IconTile.red,
              () => createFromPdf(context, ref),
            ),
          ],
        ])
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: row,
            ),
          ),
      ],
    );
  }
}
