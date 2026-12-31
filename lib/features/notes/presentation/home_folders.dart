import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../folders/application/folders_providers.dart';
import '../../folders/presentation/folder_tile.dart';

/// The folders above the notes; nothing when there are none.
class HomeFolders extends ConsumerWidget {
  const HomeFolders({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(foldersProvider).value ?? const [];
    if (folders.isEmpty) return const SizedBox.shrink();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 230,
        mainAxisExtent: 100,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
      ),
      itemCount: folders.length,
      itemBuilder: (_, index) =>
          FolderTile(key: ValueKey(folders[index].id), folder: folders[index]),
    );
  }
}
