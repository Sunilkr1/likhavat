import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/glass.dart';
import '../../folders/application/folders_providers.dart';
import '../../folders/presentation/app_sidebar.dart';
import '../../settings/application/settings_controller.dart';
import '../application/notes_providers.dart';
import '../domain/note.dart';
import '../domain/notes_filter.dart';
import 'create_note.dart';
import 'home_overview.dart';
import 'note_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// Landscape tablets show the sidebar; narrower windows use a drawer.
  static const _sidebarBreakpoint = 900.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = MediaQuery.sizeOf(context).width >= _sidebarBreakpoint;
    final filter = ref.watch(notesFilterProvider);
    final inTrash = filter.section == NotesSection.trash;
    return GlassBackdrop(
      child: Row(
        children: [
          if (wide) const SizedBox(width: 300, child: AppSidebar()),
          Expanded(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              drawer: wide
                  ? null
                  : Drawer(
                      child: Builder(
                        builder: (context) => AppSidebar(
                          onNavigate: () => Scaffold.of(context).closeDrawer(),
                        ),
                      ),
                    ),
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                title: Text(_title(ref, filter)),
                actions: [
                  const _SortMenu(),
                  if (inTrash)
                    TextButton(
                      onPressed: () => _emptyTrash(context, ref),
                      child: const Text('Empty trash'),
                    ),
                  const SizedBox(width: 8),
                ],
              ),
              body: const Column(
                children: [
                  _SearchField(),
                  Expanded(child: _NotesGrid()),
                ],
              ),
              floatingActionButton: inTrash ? null : const _NewNoteButton(),
            ),
          ),
        ],
      ),
    );
  }

  String _title(WidgetRef ref, NotesFilter filter) => switch (filter.section) {
    NotesSection.all => 'All notes',
    NotesSection.favorites => 'Favourites',
    NotesSection.trash => 'Trash',
    NotesSection.folder =>
      (ref.watch(foldersProvider).value ?? const [])
              .where((f) => f.id == filter.folderId)
              .firstOrNull
              ?.name ??
          'Folder',
  };

  Future<void> _emptyTrash(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(notesRepositoryProvider);
    final confirmed = await confirmDialog(
      context,
      title: 'Empty trash?',
      message: 'All notes in the trash will be deleted forever.',
      action: 'Delete all',
    );
    if (confirmed) await repository.emptyTrash();
  }
}

class _SearchField extends ConsumerStatefulWidget {
  const _SearchField();

  @override
  ConsumerState<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<_SearchField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search(String query) =>
      ref.read(notesFilterProvider.notifier).search(query);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
    child: ValueListenableBuilder(
      valueListenable: _controller,
      builder: (context, value, _) => TextField(
        controller: _controller,
        onChanged: _search,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search notes',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _controller.clear();
                    _search('');
                  },
                ),
          filled: true,
          fillColor: Theme.of(context).colorScheme.surfaceContainer
              .withValues(alpha: 0.7),
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    ),
  );
}

class _SortMenu extends ConsumerWidget {
  const _SortMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return PopupMenuButton<NotesSort>(
      tooltip: 'Sort by',
      icon: const Icon(Icons.sort),
      initialValue: settings.sort,
      onSelected: (sort) => ref
          .read(settingsProvider.notifier)
          .update(settings.copyWith(sort: sort)),
      itemBuilder: (_) => [
        for (final sort in NotesSort.values)
          PopupMenuItem(value: sort, child: Text(sort.label)),
      ],
    );
  }
}

class _NotesGrid extends ConsumerWidget {
  const _NotesGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(notesListProvider);
    final notes = result.value;
    if (notes == null) {
      return Center(
        child: result.hasError
            ? const Text('Notes could not be loaded.')
            : const CircularProgressIndicator(),
      );
    }
    final filter = ref.watch(notesFilterProvider);
    final overview =
        filter.section == NotesSection.all && filter.query.trim().isEmpty;
    if (notes.isEmpty && !overview) return const _EmptyState();
    return CustomScrollView(
      slivers: [
        if (overview)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: HomeOverview(latest: _latest(notes)),
            ),
          ),
        if (notes.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(padding: EdgeInsets.all(24), child: _EmptyState()),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 210,
                mainAxisExtent: 252,
                mainAxisSpacing: 18,
                crossAxisSpacing: 20,
              ),
              itemCount: notes.length,
              itemBuilder: (_, index) =>
                  NoteCard(key: ValueKey(notes[index].id), note: notes[index]),
            ),
          ),
      ],
    );
  }

  static Note? _latest(List<Note> notes) => notes.isEmpty
      ? null
      : notes.reduce((a, b) => a.updatedAt.isAfter(b.updatedAt) ? a : b);
}

class _EmptyState extends ConsumerWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(notesFilterProvider);
    final message = filter.query.trim().isNotEmpty
        ? 'No notes match your search'
        : switch (filter.section) {
            NotesSection.trash => 'Trash is empty',
            NotesSection.favorites => 'Star a note to find it here',
            _ => 'No notes yet. Tap New note to start.',
          };
    return Center(
      child: Text(message, style: Theme.of(context).textTheme.bodyLarge),
    );
  }
}

class _NewNoteButton extends ConsumerWidget {
  const _NewNoteButton();

  static const _icons = {
    NoteType.text: Icons.text_snippet_outlined,
    NoteType.checklist: Icons.checklist,
    NoteType.drawing: Icons.draw_outlined,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) => MenuAnchor(
    menuChildren: [
      for (final type in NoteType.values)
        MenuItemButton(
          leadingIcon: Icon(_icons[type]),
          onPressed: () => createNote(context, ref, type),
          child: Text(type.label),
        ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.picture_as_pdf_outlined),
        onPressed: () => createFromPdf(context, ref),
        child: const Text('Write on a PDF'),
      ),
    ],
    builder: (_, menu, _) => FloatingActionButton.extended(
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      icon: const Icon(Icons.add),
      label: const Text('New note'),
    ),
  );
}
