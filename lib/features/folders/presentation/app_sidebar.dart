import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/icon_tile.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/domain/notes_filter.dart';
import '../../settings/presentation/legal_screen.dart';
import '../../settings/presentation/settings_screen.dart';

class AppSidebar extends ConsumerWidget {
  const AppSidebar({this.onNavigate, super.key});

  /// Called after a destination is chosen, e.g. to close a drawer.
  final VoidCallback? onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(notesFilterProvider);

    Widget section(
      NotesSection section,
      IconData icon,
      String label,
      Color color,
    ) => _SidebarTile(
      icon: icon,
      iconColor: color,
      label: label,
      selected: filter.section == section,
      onTap: () {
        ref.read(notesFilterProvider.notifier).showSection(section);
        onNavigate?.call();
      },
    );

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer
          .withValues(alpha: onNavigate == null ? 0.6 : 1),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    child: Text(
                      'Likhavat',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  section(
                    NotesSection.all,
                    Icons.notes,
                    'All notes',
                    IconTile.blue,
                  ),
                  section(
                    NotesSection.favorites,
                    Icons.star,
                    'Favourites',
                    IconTile.orange,
                  ),
                  section(
                    NotesSection.trash,
                    Icons.delete,
                    'Trash',
                    IconTile.red,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _SidebarTile(
                icon: Icons.shield,
                iconColor: IconTile.teal,
                label: 'Privacy and terms',
                selected: false,
                onTap: () {
                  onNavigate?.call();
                  LegalScreen.open(context, LegalDocument.privacy);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: _SidebarTile(
                icon: Icons.settings,
                label: 'Settings',
                selected: false,
                onTap: () {
                  onNavigate?.call();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.iconColor = IconTile.grey,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: IconTile(icon, iconColor),
    title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    selected: selected,
    selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
    contentPadding: const EdgeInsets.only(left: 16, right: 4),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    onTap: onTap,
  );
}
