import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../folders/presentation/app_sidebar.dart';
import '../application/notes_providers.dart';
import '../domain/note.dart';
import '../domain/notes_filter.dart';
import 'create_note.dart';
import 'home_folders.dart';
import 'home_header.dart';
import 'note_card.dart';
import 'start_cards.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// Landscape tablets show the sidebar; narrower windows use a drawer.
  static const _sidebarBreakpoint = 900.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = MediaQuery.sizeOf(context).width >= _sidebarBreakpoint;
    final inTrash =
        ref.watch(notesFilterProvider).section == NotesSection.trash;
    final page = Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      drawer: wide
          ? null
          : Drawer(
              child: Builder(
                builder: (context) => AppSidebar(
                  onNavigate: () => Scaffold.of(context).closeDrawer(),
                ),
              ),
            ),
      body: Stack(
        children: [
          const HomeGlow(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Builder(
                  builder: (context) => HomeHeader(
                    onOpenMenu: wide
                        ? null
                        : () => Scaffold.of(context).openDrawer(),
                  ),
                ),
                const Expanded(child: _NotesGrid()),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: inTrash ? null : const _NewNoteButton(),
    );
    if (!wide) return page;
    return Row(
      children: [
        SizedBox(
          width: 280 + MediaQuery.paddingOf(context).left,
          child: MediaQuery.removePadding(
            context: context,
            removeRight: true,
            child: const AppSidebar(),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeLeft: true,
            child: page,
          ),
        ),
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
    return CustomScrollView(
      slivers: [
        if (overview)
          const SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(child: HomeFolders()),
          ),
        if (notes.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: overview ? const StartCards() : const _EmptyState(),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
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
            _ => 'No notes here yet',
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
    builder: (_, menu, _) => FloatingActionButton(
      tooltip: 'New note',
      shape: const CircleBorder(),
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      child: const Icon(Icons.add, size: 28),
    ),
  );
}
