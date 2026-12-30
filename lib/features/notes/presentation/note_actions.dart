import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/dialogs.dart';
import '../../export/presentation/export_sheet.dart';
import '../../folders/application/folders_providers.dart';
import '../../folders/presentation/folder_badge.dart';
import '../application/notes_providers.dart';
import '../domain/note.dart';

enum _Action {
  pin,
  favorite,
  move,
  color,
  download,
  trash,
  restore,
  deleteForever,
}

class NoteActionsButton extends ConsumerWidget {
  const NoteActionsButton({required this.note, super.key});
  final Note note;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<_Action>(
    tooltip: 'Note options',
    onSelected: (action) => _run(context, ref, action),
    itemBuilder: (_) => [
      for (final (action, label)
          in note.isDeleted
              ? const [
                  (_Action.restore, 'Restore'),
                  (_Action.deleteForever, 'Delete forever'),
                ]
              : [
                  (_Action.pin, note.isPinned ? 'Unpin' : 'Pin'),
                  (
                    _Action.favorite,
                    note.isFavorite
                        ? 'Remove from favourites'
                        : 'Add to favourites',
                  ),
                  (_Action.move, 'Move to folder'),
                  (_Action.color, 'Colour'),
                  (_Action.download, 'Download or share'),
                  (_Action.trash, 'Move to trash'),
                ])
        PopupMenuItem(value: action, child: Text(label)),
    ],
  );

  Future<void> _run(BuildContext context, WidgetRef ref, _Action action) async {
    final repository = ref.read(notesRepositoryProvider);
    switch (action) {
      case _Action.pin:
        await repository.setPinned(note.id, !note.isPinned);
      case _Action.favorite:
        await repository.setFavorite(note.id, !note.isFavorite);
      case _Action.download:
        await showExportSheet(context, note.id);
      case _Action.restore:
        await repository.restore(note.id);
      case _Action.trash:
        final messenger = ScaffoldMessenger.of(context);
        await repository.moveToTrash(note.id);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('Moved to trash for 30 days'),
              persist: false,
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => repository.restore(note.id),
              ),
            ),
          );
      case _Action.deleteForever:
        final confirmed = await confirmDialog(
          context,
          title: 'Delete forever?',
          message: 'This note cannot be recovered.',
          action: 'Delete',
        );
        if (confirmed) await repository.deleteForever(note.id);
      case _Action.move:
        final folders = await ref.read(foldersProvider.future);
        if (!context.mounted) return;
        // Wrapped in a record to tell "No folder" from a dismissed dialog.
        final choice = await showDialog<(String?,)>(
          context: context,
          builder: (context) => AppDialog(
            title: 'Move to folder',
            actions: [DialogAction.cancel(context)],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (id, name, look) in [
                  (null, 'No folder', null),
                  for (final folder in folders)
                    (folder.id, folder.name, folder.look),
                ])
                  ListTile(
                    leading: look == null
                        ? const Icon(Icons.folder_off_outlined, size: 34)
                        : FolderBadge(look: look),
                    title: Text(name),
                    selected: id == note.folderId,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onTap: () => Navigator.pop(context, (id,)),
                  ),
              ],
            ),
          ),
        );
        if (choice != null) await repository.moveToFolder(note.id, choice.$1);
      case _Action.color:
        final color = await showDialog<int>(
          context: context,
          builder: (context) => AppDialog(
            title: 'Cover colour',
            actions: [DialogAction.cancel(context)],
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (index, (name, color)) in NotePalette.colors.indexed)
                  ChoiceTile(
                    label: name,
                    selected: index == note.color,
                    onTap: () => Navigator.pop(context, index),
                    child: color == null
                        ? const Icon(Icons.format_color_reset)
                        : Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                  ),
              ],
            ),
          ),
        );
        if (color != null) await repository.setColor(note.id, color);
    }
  }
}
