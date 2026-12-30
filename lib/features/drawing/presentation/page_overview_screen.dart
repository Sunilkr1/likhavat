import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dialogs.dart';
import '../application/drawing_providers.dart';
import '../domain/drawing_document.dart';
import '../domain/stroke.dart';
import 'page_layers.dart';

/// All pages at once. Tap opens a page, long press and drag reorders.
/// Pops with the index of the page to open.
class PageOverviewScreen extends ConsumerStatefulWidget {
  const PageOverviewScreen({
    required this.noteId,
    required this.document,
    required this.currentPage,
    required this.onMove,
    super.key,
  });

  final String noteId;
  final DrawingDocument document;
  final int currentPage;

  /// Moves a page and returns the updated document.
  final Future<DrawingDocument> Function(int from, int to) onMove;

  @override
  ConsumerState<PageOverviewScreen> createState() => _PageOverviewScreenState();
}

class _PageOverviewScreenState extends ConsumerState<PageOverviewScreen> {
  late var _document = widget.document;
  late final _current = widget.document.pages[widget.currentPage];

  /// Part of the preview key: a new value reloads the miniatures.
  var _loadedAt = DateTime.now();
  bool _moving = false;

  Future<void> _move(int from, int to) async {
    if (from == to || _moving) return;
    _moving = true;
    try {
      final updated = await widget.onMove(from, to);
      if (!mounted) return;
      setState(() {
        _document = updated;
        _loadedAt = DateTime.now();
      });
    } on Exception catch (error) {
      debugPrint('Moving a page failed: $error');
      if (mounted) showMessage(context, 'The page could not be moved.');
    } finally {
      _moving = false;
    }
  }

  Future<void> _askTarget(int from) async {
    final answer = await textInputDialog(
      context,
      title: 'Move page ${from + 1} to position (1–${_document.pageCount})',
      initial: '${from + 1}',
    );
    if (answer == null || !mounted) return;
    final target = int.tryParse(answer);
    if (target == null || target < 1 || target > _document.pageCount) {
      showMessage(context, 'Enter a number from 1 to ${_document.pageCount}');
      return;
    }
    await _move(from, target - 1);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('All pages')),
    body: Column(
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('Tap to open. Hold and drag to change the order.'),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisExtent: 290,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            itemCount: _document.pageCount,
            itemBuilder: _buildPage,
          ),
        ),
      ],
    ),
  );

  Widget _buildPage(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    final miniature = _Miniature(
      noteId: widget.noteId,
      page: index,
      loadedAt: _loadedAt,
    );
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != index,
      onAcceptWithDetails: (details) => _move(details.data, index),
      builder: (context, candidates, _) => LongPressDraggable<int>(
        data: index,
        feedback: Material(
          elevation: 8,
          child: SizedBox(
            width: 140,
            height: 140 / DrawingPage.size.aspectRatio,
            child: UncontrolledProviderScope(
              container: ProviderScope.containerOf(this.context),
              child: miniature,
            ),
          ),
        ),
        child: InkWell(
          onTap: () => Navigator.pop(context, index),
          child: Column(
            children: [
              Expanded(
                child: AspectRatio(
                  aspectRatio: DrawingPage.size.aspectRatio,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      border: Border.all(
                        width: candidates.isNotEmpty ? 5 : 1,
                        color: candidates.isNotEmpty
                            ? scheme.primary
                            : scheme.outlineVariant,
                      ),
                    ),
                    child: miniature,
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${index + 1}',
                    style: identical(_document.pages[index], _current)
                        ? TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          )
                        : null,
                  ),
                  IconButton(
                    tooltip: 'Move page ${index + 1}',
                    icon: const Icon(Icons.swap_vert, size: 20),
                    onPressed: () => _askTarget(index),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Miniature extends ConsumerWidget {
  const _Miniature({
    required this.noteId,
    required this.page,
    required this.loadedAt,
  });

  final String noteId;
  final int page;
  final DateTime loadedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageMiniature(
    assets: ref.watch(assetRepositoryProvider),
    page: ref
        .watch(
          pagePreviewProvider((
            noteId: noteId,
            page: page,
            updatedAt: loadedAt,
          )),
        )
        .value,
  );
}
