import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/fonts.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/glass.dart';
import '../../folders/application/folders_providers.dart';
import '../../settings/application/settings_controller.dart';
import '../application/notes_providers.dart';
import '../domain/notes_filter.dart';

/// Greeting, search, sections and order of the notes.
class HomeHeader extends ConsumerWidget {
  const HomeHeader({this.onOpenMenu, super.key});

  /// Opens the drawer where the sidebar has no room.
  final VoidCallback? onOpenMenu;

  static String greeting(int hour) => switch (hour) {
    >= 4 && < 12 => 'Good morning',
    >= 12 && < 17 => 'Good afternoon',
    >= 17 && < 22 => 'Good evening',
    _ => 'Writing late?',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(notesFilterProvider);
    final theme = Theme.of(context);
    final folder = (ref.watch(foldersProvider).value ?? const [])
        .where((f) => f.id == filter.folderId)
        .firstOrNull;
    final (title, subtitle) = switch (filter.section) {
      NotesSection.all => (
        greeting(DateTime.now().hour),
        'What will you write today?',
      ),
      NotesSection.favorites => ('Favourites', 'The notes you starred'),
      NotesSection.trash => ('Trash', 'Notes stay here for 30 days'),
      NotesSection.folder => (
        folder?.name ?? 'Folder',
        folder?.noteCount == 1 ? '1 note' : '${folder?.noteCount ?? 0} notes',
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (onOpenMenu != null)
                IconButton(
                  tooltip: 'Open menu',
                  onPressed: onOpenMenu,
                  icon: const Icon(Icons.menu),
                ),
              const Spacer(),
              const Flexible(
                flex: 4,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(width: 300, child: _SearchField()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.displaySmall?.copyWith(
                fontFamily: AppFonts.heading,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (section, icon, label) in const [
                        (NotesSection.all, null, 'All'),
                        (
                          NotesSection.favorites,
                          Icons.star_outline,
                          'Favourites',
                        ),
                        (NotesSection.trash, Icons.delete_outline, 'Trash'),
                      ])
                        _SectionTab(
                          icon: icon,
                          label: label,
                          selected: filter.section == section,
                          onTap: () => ref
                              .read(notesFilterProvider.notifier)
                              .showSection(section),
                        ),
                    ],
                  ),
                ),
              ),
              if (filter.section == NotesSection.trash)
                TextButton(
                  onPressed: () => _emptyTrash(context, ref),
                  child: const Text('Empty trash'),
                ),
              const _SortMenu(),
            ],
          ),
        ],
      ),
    );
  }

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

class _SectionTab extends StatelessWidget {
  const _SectionTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData? icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: selected ? scheme.primary : scheme.onSurface,
          backgroundColor: selected ? scheme.secondaryContainer : null,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          minimumSize: const Size(0, 42),
          shape: const StadiumBorder(),
        ),
        onPressed: onTap,
        icon: icon == null ? null : Icon(icon, size: 20),
        label: Text(label),
      ),
    );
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
  Widget build(BuildContext context) => Glass(
    radius: 24,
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
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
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
      initialValue: settings.sort,
      onSelected: (sort) => ref
          .read(settingsProvider.notifier)
          .update(settings.copyWith(sort: sort)),
      itemBuilder: (_) => [
        for (final sort in NotesSort.values)
          PopupMenuItem(value: sort, child: Text(sort.label)),
      ],
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          spacing: 6,
          children: [
            const Icon(Icons.arrow_downward, size: 18),
            Text(
              settings.sort.label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// Blue light with a grid of small dots, fading into the page.
class HomeGlow extends StatelessWidget {
  const HomeGlow({super.key});

  static const height = 240.0;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size(double.infinity, height),
      painter: _GlowPainter(Theme.of(context).brightness == Brightness.dark),
    ),
  );
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final strength = dark ? 0.4 : 1.0;
    canvas
      ..save()
      ..clipRect(rect);
    for (final (x, radius, color) in const [
      (0.46, 0.34, Color(0xFF6FA8F7)),
      (0.78, 0.3, Color(0xFFA9E6EA)),
    ]) {
      final center = Offset(size.width * x, -size.height * 0.12);
      final area = Rect.fromCenter(
        center: center,
        width: size.width * radius * 2.2,
        height: size.height * 2,
      );
      // An ellipse: the gradient is round in a unit square stretched over it.
      canvas
        ..save()
        ..translate(area.left, area.top)
        ..scale(area.width, area.height)
        ..drawRect(
          const Rect.fromLTWH(0, 0, 1, 1),
          Paint()
            ..shader = RadialGradient(
              colors: [
                color.withValues(alpha: strength),
                color.withValues(alpha: strength * 0.45),
                color.withValues(alpha: 0),
              ],
              stops: const [0, 0.5, 1],
            ).createShader(const Rect.fromLTWH(0, 0, 1, 1)),
        )
        ..restore();
    }
    final dot = Paint()
      ..color = Colors.white.withValues(alpha: dark ? 0.16 : 0.75);
    for (var y = 9.0; y < size.height; y += 14) {
      for (var x = 7.0; x < size.width; x += 14) {
        canvas.drawCircle(Offset(x, y), 1, dot);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) => oldDelegate.dark != dark;
}
