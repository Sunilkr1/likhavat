import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../notes/application/notes_providers.dart';
import '../../notes/domain/notes_filter.dart';
import '../../settings/presentation/legal_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../application/folders_providers.dart';
import 'folder_actions.dart';
import 'folder_badge.dart';

class AppSidebar extends ConsumerWidget {
  const AppSidebar({this.onNavigate, super.key});

  /// Called after a destination is chosen, e.g. to close a drawer.
  final VoidCallback? onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final filter = ref.watch(notesFilterProvider);
    final folders = ref.watch(foldersProvider).value ?? const [];
    final notifier = ref.read(notesFilterProvider.notifier);
    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 22),
                      child: Text(
                        'Likhavat',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _SidebarTile(
                      leading: const Icon(Icons.home_outlined),
                      label: 'Home',
                      selected: filter.section == NotesSection.all,
                      onTap: () {
                        notifier.showSection(NotesSection.all);
                        onNavigate?.call();
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 14, top: 18),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Folders',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton(
                            tooltip: 'New folder',
                            icon: const Icon(Icons.add),
                            onPressed: () => createFolder(context, ref),
                          ),
                        ],
                      ),
                    ),
                    for (final folder in folders)
                      _SidebarTile(
                        leading: FolderBadge(look: folder.look, size: 28),
                        label: folder.name,
                        selected: filter.folderId == folder.id,
                        onTap: () {
                          notifier.showSection(
                            NotesSection.folder,
                            folderId: folder.id,
                          );
                          onNavigate?.call();
                        },
                      ),
                  ],
                ),
              ),
              _SidebarTile(
                leading: const Icon(Icons.shield_outlined),
                label: 'Privacy and terms',
                onTap: () {
                  onNavigate?.call();
                  LegalScreen.open(context, LegalDocument.privacy);
                },
              ),
              _SidebarTile(
                leading: const Icon(Icons.settings_outlined),
                label: 'Settings',
                onTap: () {
                  onNavigate?.call();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.leading,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final Widget leading;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: SizedBox(width: 28, child: Center(child: leading)),
    title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    selected: selected,
    selectedTileColor: Theme.of(context).colorScheme.onSurface
        .withValues(alpha: 0.08),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
    minTileHeight: 50,
    shape: const StadiumBorder(),
    onTap: onTap,
  );
}
