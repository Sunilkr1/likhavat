import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/dialogs.dart';
import '../../browser/domain/web_address.dart';
import '../../browser/presentation/browser_split.dart';
import '../../editor/application/autosave.dart';
import '../../export/presentation/export_sheet.dart';
import '../../handwriting/data/page_text_indexer.dart';
import '../../handwriting/domain/ink_layout.dart';
import '../../handwriting/presentation/read_ink_dialog.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/domain/note.dart';
import '../../settings/application/settings_controller.dart';
import '../../settings/domain/app_settings.dart';
import '../application/drawing_controller.dart';
import '../application/drawing_providers.dart';
import '../domain/drawing_document.dart';
import '../domain/page_block.dart';
import '../domain/paper_style.dart';
import '../domain/stroke.dart';
import 'block_dialogs.dart';
import 'drawing_canvas.dart';
import 'drawing_toolbar.dart';
import 'page_overview_screen.dart';
import 'paper_picker.dart';

class DrawingEditor extends ConsumerStatefulWidget {
  const DrawingEditor({
    required this.note,
    required this.isNew,
    this.renameRequests,
    super.key,
  });
  final Note note;
  final bool isNew;

  /// Fires when the note's own tab is tapped.
  final Listenable? renameRequests;

  @override
  ConsumerState<DrawingEditor> createState() => _DrawingEditorState();
}

class _DrawingEditorState extends ConsumerState<DrawingEditor>
    with AutosaveMixin {
  late final _notes = ref.read(notesRepositoryProvider);
  late final _drawings = ref.read(drawingRepositoryProvider);
  late final _indexer = ref.read(pageTextIndexerProvider);
  late final _assets = ref.read(assetRepositoryProvider);
  late final _controller = DrawingController(_drawings, widget.note.id);
  late String _title = widget.note.title;
  bool _browserOpen = false;

  /// The open menu, if any.
  MenuController? _openMenu;
  late var _document = DrawingDocument.decode(widget.note.content);
  bool _detailsChanged = false;

  /// Whether the search text has to be rebuilt.
  bool _edited = false;

  /// Kept here because `ref` cannot be used in dispose.
  bool _searchInk = false;
  bool _stylusSeen = false;

  @override
  void initState() {
    super.initState();
    // Resolve while `ref` is usable; all are needed again in dispose.
    _notes;
    _assets;
    _indexer;
    _controller
      ..smartScript = ref.read(settingsProvider).smartScript
      ..onTextTap = _onTextTap;
    _controller.addListener(() {
      if (!_controller.isActive && _controller.hasUnsavedChanges) {
        scheduleSave();
      }
    });
    widget.renameRequests?.addListener(_rename);
    _guard(() => _openPage(0));
  }

  @override
  Future<void> persist() async {
    _edited = true;
    final inkSaved = _controller.save();
    if (_detailsChanged) {
      _detailsChanged = false;
      await _notes.updateContent(
        widget.note.id,
        title: _title,
        content: _document.encode(),
        plainText: widget.note.plainText, // Rebuilt when the note closes.
      );
    }
    await inkSaved;
  }

  @override
  void dispose() {
    widget.renameRequests?.removeListener(_rename);
    final untitled = _title.isEmpty;
    final saved = closeAutosave();
    final discardable = widget.isNew && untitled && _document.pageCount == 1;
    final (notes, drawings, assets) = (_notes, _drawings, _assets);
    final (id, backgrounds) = (widget.note.id, _document.backgroundIds);
    final (indexer, edited) = (_indexer, _edited);
    final (pageCount, searchInk) = (_document.pageCount, _searchInk);
    saved.then((_) async {
      if (discardable && !await drawings.hasContent(id)) {
        await notes.deleteForever(id);
      } else {
        await assets.deleteUnused(id, backgrounds);
        if (edited) {
          await indexer.index(id, pageCount: pageCount, readInk: searchInk);
        }
      }
    });
    _controller.dispose();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on Exception catch (error) {
      debugPrint('Drawing action failed: $error');
      if (mounted) showMessage(context, 'Something went wrong. Try again.');
    }
  }

  void _changeDetails([DrawingDocument? document]) {
    _detailsChanged = true;
    if (document != null) setState(() => _document = document);
    scheduleSave();
  }

  Future<void> _rename() async {
    final title = await textInputDialog(
      context,
      title: 'Name of this note',
      initial: _title,
      maxLength: 100,
    );
    if (title == null || !mounted) return;
    _title = title;
    _changeDetails();
    await flush();
  }

  void _onStylusDetected() {
    // Only once per session, so finger drawing can still be turned back on.
    if (_stylusSeen) return;
    _stylusSeen = true;
    final settings = ref.read(settingsProvider);
    if (!settings.fingerDrawing) return;
    ref
        .read(settingsProvider.notifier)
        .update(settings.copyWith(fingerDrawing: false));
    showMessage(context, 'Pencil detected: fingers now move and zoom the page');
  }

  Future<void> _addPage() async {
    final paper = await showPaperPicker(
      context,
      title: 'Add a page',
      selected: _document.pages[_controller.page].paper,
    );
    if (paper == null || !mounted) return;
    _changeDetails(_document.addPage(paper));
    await _openPage(_document.pageCount - 1);
  }

  Future<void> _changePaper() async {
    final page = _controller.page;
    final paper = await showPaperPicker(
      context,
      title: 'Page type',
      selected: _document.pages[page].paper,
    );
    if (paper == null || !mounted) return;
    _changeDetails(_document.setPaper(page, paper));
    _adaptInk();
  }

  Future<void> _openPage(int page) async {
    await _controller.openPage(page);
    if (mounted) _adaptInk();
  }

  /// Keeps the pen visible on the paper of the current page.
  void _adaptInk() => _controller.adaptInkTo(
    dark: _document.pages[_controller.page].paper == PaperStyle.dark,
  );

  Future<DrawingDocument> _movePage(int from, int to) async {
    await flush();
    final updated = _document.movePage(from, to);
    await _controller.movePage(from, to, updated);
    if (mounted) setState(() => _document = updated);
    return updated;
  }

  Future<void> _showPages() async {
    await flush();
    if (!mounted) return;
    final page = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => PageOverviewScreen(
          noteId: widget.note.id,
          document: _document,
          currentPage: _controller.page,
          onMove: _movePage,
        ),
      ),
    );
    if (page != null && mounted) await _openPage(page);
  }

  Future<void> _addPhoto(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final image = await decodeImageFromList(bytes);
    final size = Size(image.width.toDouble(), image.height.toDouble());
    image.dispose();
    final id = await _assets.add(widget.note.id, bytes);
    if (mounted) _controller.insertImage(id, size);
  }

  static const _defaultFontSize = 26.0;
  static const _sideMargin = 60.0;

  void _onTextTap(Offset position, PageBlock? block) => _guard(
    () => block == null ? _addText(position: position) : _editBlock(block),
  );

  Future<void> _addText({Offset? position, bool link = false}) async {
    final entry = await showTextBlockDialog(context, withLink: link);
    if (entry == null || !mounted) return;
    _controller.insert([
      _textBlock(entry.text, position ?? _freeSpot(), link: entry.link),
    ]);
  }

  /// The text tool's colour; its default turns white on dark paper.
  int get _textColor {
    const black = 0xFF1B1B1F;
    final chosen = _controller.colorOf(DrawingTool.text)!;
    final dark = _document.pages[_controller.page].paper == PaperStyle.dark;
    return dark && chosen == black ? 0xFFFFFFFF : chosen;
  }

  PageText _textBlock(String text, Offset position, {String? link}) {
    // Keep a readable width even when tapping near the right edge.
    final left = position.dx.clamp(0.0, DrawingPage.size.width * 0.7);
    PageText at(double fontSize) => PageText(
      id: '',
      seq: 0,
      position: Offset(left, position.dy),
      width: DrawingPage.size.width - left - _sideMargin,
      fontSize: fontSize,
      color: link != null ? 0xFF1D4ED8 : _textColor,
      text: text,
      link: link,
    );
    // Long text shrinks to fit the page.
    var fontSize = _defaultFontSize;
    var block = at(fontSize);
    while (block.bounds.height > DrawingPage.size.height && fontSize > 8) {
      block = at(fontSize -= 2);
    }
    return block;
  }

  /// Below the blocks and photos already there, while the page has room.
  Offset _freeSpot() {
    final placed = _controller.items.where((i) => i is! Stroke);
    final bottom = placed.fold(
      180.0,
      (y, i) => i.bounds.bottom > y ? i.bounds.bottom : y,
    );
    final hasRoom = bottom < DrawingPage.size.height * 0.85;
    return Offset(_sideMargin * 2, hasRoom ? bottom + 20 : 200);
  }

  Future<void> _addTable() async {
    final rows = await showTableDialog(context);
    if (rows == null || !mounted) return;
    _controller.insert([
      PageTable(
        id: '',
        seq: 0,
        position: _freeSpot(),
        width: DrawingPage.size.width - _sideMargin * 4,
        fontSize: 22,
        color: _document.pages[_controller.page].paper == PaperStyle.dark
            ? 0xFFFFFFFF
            : 0xFF1B1B1F,
        rows: rows,
      ),
    ]);
  }

  Future<void> _editBlock(PageBlock block) async {
    switch (block) {
      case PageTable():
        final rows = await showTableDialog(context, rows: block.rows);
        if (rows == null || !mounted) return;
        _controller.replace([block], block.withRows(rows));
      case PageText():
        final entry = await showTextBlockDialog(
          context,
          text: block.text,
          link: block.link,
          withLink: block.link != null,
        );
        if (entry == null || !mounted) return;
        _controller.replace([block], block.withText(entry.text, entry.link));
      case PageSticker(isLabel: true):
        final text = await textInputDialog(
          context,
          title: 'Label',
          initial: block.text,
          maxLength: PageSticker.maxLabelLength,
        );
        if (text == null || !mounted) return;
        _controller.replace([block], block.withText(text));
      case PageSticker():
        break;
    }
  }

  Future<void> _openLink(String link) async {
    final uri = parseWebLink(link);
    final opened =
        uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) showMessage(context, 'This link cannot be opened');
  }

  Future<void> _readInk(List<Stroke> strokes) async {
    final result = await showReadInkDialog(context, strokes);
    if (result == null || !mounted) return;
    final area = inkBounds(strokes);
    final block = _textBlock(
      result.text,
      result.replace ? area.topLeft : area.bottomLeft + const Offset(0, 20),
    );
    if (result.replace) {
      _controller.replace(strokes, block);
    } else {
      _controller.insert([block]);
    }
  }

  void _toggleSmartScript() {
    final settings = ref.read(settingsProvider);
    final on = !settings.smartScript;
    _controller.smartScript = on;
    ref
        .read(settingsProvider.notifier)
        .update(settings.copyWith(smartScript: on));
    showMessage(
      context,
      on
          ? 'Smart Script on: writing is tidied when you pause. '
                'Draw a line through a word to delete it.'
          : 'Smart Script off',
    );
  }

  /// Menu of a bar. While it is open, the page takes no ink and going back
  /// only closes the menu.
  Widget _barMenu({
    required MenuController controller,
    required String tooltip,
    required IconData icon,
    required List<Widget> children,
  }) => MenuAnchor(
    controller: controller,
    onOpen: () => setState(() => _openMenu = controller),
    onClose: () {
      if (mounted && _openMenu == controller) setState(() => _openMenu = null);
    },
    menuChildren: children,
    builder: (_, menu, _) => IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
    ),
  );

  final _insertMenuController = MenuController();
  final _moreMenuController = MenuController();

  Widget _insertMenu() => _barMenu(
    controller: _insertMenuController,
    tooltip: 'Insert',
    icon: Icons.add,
    children: [
      for (final (icon, label, action) in [
        (
          Icons.photo_library_outlined,
          'Photo',
          () => _addPhoto(ImageSource.gallery),
        ),
        (
          Icons.photo_camera_outlined,
          'Camera',
          () => _addPhoto(ImageSource.camera),
        ),
        (Icons.title, 'Text', _addText),
        (Icons.table_chart_outlined, 'Table', _addTable),
        (Icons.link, 'Link', () => _addText(link: true)),
      ])
        MenuItemButton(
          leadingIcon: Icon(icon),
          onPressed: () => _guard(action),
          child: Text(label),
        ),
    ],
  );

  Future<void> _export() async {
    await _controller.save();
    _detailsChanged = true;
    await persist();
    if (!mounted) return;
    await showExportSheet(context, widget.note.id, page: _controller.page);
  }

  void _toggleLock() {
    final settings = ref.read(settingsProvider);
    ref
        .read(settingsProvider.notifier)
        .update(settings.copyWith(pageLocked: !settings.pageLocked));
    showMessage(
      context,
      settings.pageLocked
          ? 'Page unlocked: two fingers move and zoom'
          : 'Page locked: it will not move while you write',
    );
  }

  Future<void> _deletePage() async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete this page?',
      message: 'Everything on it is deleted and cannot be recovered.',
      action: 'Delete',
    );
    if (!confirmed || !mounted) return;
    await flush();
    final updated = _document.removePage(_controller.page);
    await _controller.deletePage(updated);
    if (!mounted) return;
    setState(() => _document = updated);
    _adaptInk();
  }

  void _toggleFingerDrawing() {
    final settings = ref.read(settingsProvider);
    final on = !settings.fingerDrawing;
    ref
        .read(settingsProvider.notifier)
        .update(settings.copyWith(fingerDrawing: on));
    showMessage(
      context,
      on ? 'Fingers draw' : 'Only the pencil draws; fingers move the page',
    );
  }

  void _addFromWeb(PageText block) {
    _controller.insert([block]);
    showMessage(context, 'Added to the page');
  }

  Widget _moreMenu(AppSettings settings) => _barMenu(
    controller: _moreMenuController,
    tooltip: 'More',
    icon: Icons.more_horiz,
    children: [
      for (final (icon, label, action) in [
        (Icons.drive_file_rename_outline, 'Rename note', _rename),
        (Icons.dashboard_customize_outlined, 'Page type', _changePaper),
        (Icons.download, 'Download or share', _export),
      ])
        MenuItemButton(
          leadingIcon: Icon(icon),
          onPressed: () => _guard(action),
          child: Text(label),
        ),
      CheckboxMenuButton(
        value: settings.fingerDrawing,
        onChanged: (_) => _toggleFingerDrawing(),
        child: const Text('Draw with finger'),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.delete_outline),
        onPressed: _document.pageCount > 1 ? () => _guard(_deletePage) : null,
        child: const Text('Delete page'),
      ),
    ],
  );

  static const _barGap = 8.0;

  Widget _bars(AppSettings settings) => Padding(
    padding: const EdgeInsets.fromLTRB(10, _barGap, 10, 0),
    child: Column(
      spacing: _barGap,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: _barGap,
          children: [
            GlassBar(
              children: [
                BackButton(onPressed: () => Navigator.of(context).pop()),
              ],
            ),
            GlassBar(
              children: [
                IconButton(
                  tooltip: 'All pages',
                  onPressed: () => _guard(_showPages),
                  icon: const Icon(Icons.grid_view),
                ),
                IconButton(
                  tooltip: 'Add page',
                  onPressed: () => _guard(_addPage),
                  icon: const Icon(Icons.note_add_outlined),
                ),
                IconButton(
                  tooltip: 'Search the web',
                  isSelected: _browserOpen,
                  onPressed: () => setState(() => _browserOpen = !_browserOpen),
                  icon: const Icon(Icons.public),
                ),
              ],
            ),
            Flexible(
              child: ToolBar(
                controller: _controller,
                leading: [
                  IconButton(
                    tooltip: 'Undo',
                    onPressed: _controller.canUndo ? _controller.undo : null,
                    icon: const Icon(Icons.undo),
                  ),
                  IconButton(
                    tooltip: 'Redo',
                    onPressed: _controller.canRedo ? _controller.redo : null,
                    icon: const Icon(Icons.redo),
                  ),
                ],
                trailing: [
                  _insertMenu(),
                  IconButton(
                    tooltip: settings.smartScript
                        ? 'Smart Script is on'
                        : 'Smart Script is off',
                    isSelected: settings.smartScript,
                    onPressed: _toggleSmartScript,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    selectedIcon: const Icon(Icons.auto_awesome),
                  ),
                ],
              ),
            ),
            GlassBar(
              children: [
                IconButton(
                  tooltip: settings.pageLocked ? 'Unlock page' : 'Lock page',
                  isSelected: settings.pageLocked,
                  onPressed: _toggleLock,
                  icon: const Icon(Icons.lock_open),
                  selectedIcon: const Icon(Icons.lock),
                ),
                _moreMenu(settings),
              ],
            ),
          ],
        ),
        OptionsBar(
          controller: _controller,
          onEditBlock: (block) => _guard(() => _editBlock(block)),
          onOpenLink: (link) => _guard(() => _openLink(link)),
          onReadInk: (strokes) => _guard(() => _readInk(strokes)),
          onAddPhoto: () => _guard(() => _addPhoto(ImageSource.gallery)),
        ),
      ],
    ),
  );

  Widget _workspace(AppSettings settings) => ClipRect(
    child: ListenableBuilder(
      listenable: _controller,
      builder: (_, _) => PenActivity(
        writing: _controller.writing,
        child: BackdropGroup(
          child: Stack(
            children: [
              Positioned.fill(
                child: AbsorbPointer(
                  absorbing: _openMenu != null,
                  child: DrawingCanvas(
                    controller: _controller,
                    setup:
                        _document.pages[_controller.page.clamp(
                          0,
                          _document.pageCount - 1,
                        )],
                    assets: _assets,
                    locked: settings.pageLocked,
                    fingerDrawing: settings.fingerDrawing,
                    onStylusDetected: _onStylusDetected,
                    topInset: (GlassBar.height + _barGap) * 2,
                  ),
                ),
              ),
              _bars(settings),
              Positioned(
                right: 10,
                bottom: 10,
                child: PagesBar(
                  page: _controller.page,
                  pageCount: _document.pageCount,
                  onOpenPage: (page) => _guard(() => _openPage(page)),
                  onShowPages: () => _guard(_showPages),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    _searchInk = settings.searchInk;
    // The edge back-swipe would close the note mid-word, so it is off while
    // locked. The arrow in the bar always works.
    return PopScope(
      canPop: !settings.pageLocked && _openMenu == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_openMenu case final menu?) {
          menu.close();
        } else {
          showMessage(context, 'Page is locked. Use the arrow to close.');
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: SafeArea(
          child: BrowserSplit(
            open: _browserOpen,
            onClose: () => setState(() => _browserOpen = false),
            onAddText: (text) => _addFromWeb(_textBlock(text, _freeSpot())),
            onAddLink: (title, address) => _addFromWeb(
              _textBlock(title, _freeSpot(), link: address.toString()),
            ),
            child: _workspace(settings),
          ),
        ),
      ),
    );
  }
}
