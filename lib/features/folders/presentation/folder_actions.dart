import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dialogs.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/domain/notes_filter.dart';
import '../application/folders_providers.dart';
import '../domain/folder.dart';
import 'folder_dialog.dart';

Future<void> createFolder(BuildContext context, WidgetRef ref) async {
  final repository = ref.read(foldersRepositoryProvider);
  final result = await showFolderDialog(context);
  if (result != null) await repository.create(result.name, look: result.look);
}

class FolderMenu extends ConsumerWidget {
  const FolderMenu({required this.folder, this.color, super.key});
  final Folder folder;
  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
    tooltip: 'Folder options',
    iconColor: color,
    onSelected: (action) => switch (action) {
      'edit' => _edit(context, ref),
      _ => _delete(context, ref),
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'edit', child: Text('Edit name and design')),
      PopupMenuItem(value: 'delete', child: Text('Delete')),
    ],
  );

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(foldersRepositoryProvider);
    final result = await showFolderDialog(context, folder: folder);
    if (result != null) {
      await repository.update(folder.id, result.name, result.look);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(foldersRepositoryProvider);
    final filter = ref.read(notesFilterProvider.notifier);
    final wasOpen = ref.read(notesFilterProvider).folderId == folder.id;
    final confirmed = await confirmDialog(
      context,
      title: 'Delete "${folder.name}"?',
      message: 'Its notes are kept and stay in All notes.',
      action: 'Delete',
    );
    if (!confirmed) return;
    if (wasOpen) filter.showSection(NotesSection.all);
    await repository.delete(folder.id);
  }
}
