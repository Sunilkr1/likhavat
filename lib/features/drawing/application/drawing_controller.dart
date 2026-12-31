import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../handwriting/domain/ink_layout.dart';
import '../../handwriting/domain/smart_script.dart';
import '../data/drawing_repository.dart';
import '../domain/drawing_document.dart';
import '../domain/page_block.dart';
import '../domain/page_image.dart';
import '../domain/page_item.dart';
import '../domain/shapes.dart';
import '../domain/stroke.dart';
import 'laser_trail.dart';

enum DrawingTool {
  pen('Fountain pen', 1, 14),
  ballpoint('Ball pen', 1, 10),
  pencil('Pencil', 1, 10),
  highlighter('Highlighter', 10, 60),
  shape('Shapes', 1, 14),
  tape('Tape: hide answers', 20, 90),
  sticker('Stickers', 0, 0),
  laser('Laser', 3, 14),
  text('Type text', 0, 0),
  eraser('Eraser', 10, 100),
  lasso('Lasso select', 0, 0);

  const DrawingTool(this.label, this.minWidth, this.maxWidth);
  final String label;
  final double minWidth;
  final double maxWidth;

  bool get hasWidth => maxWidth > 0;
}

enum EraserMode {
  stroke('Whole line'),
  precise('Only inside the circle');

  const EraserMode(this.label);
  final String label;
}

/// One undoable step: items that appeared and items that went away.
class _Edit {
  const _Edit({this.added = const [], this.removed = const []});
  final List<PageItem> added;
  final List<PageItem> removed;
}

enum _Gesture { none, ink, shape, tap, erase, laser, lasso, move, resize }

/// Editing state of the visible page. Knows nothing about widgets, so the
/// drawing rules can be unit tested.
class DrawingController extends ChangeNotifier {
  DrawingController(this._repository, this.noteId);

  static const _minPointDistance = 1.0;
  static const _newId = Uuid();

  /// Pause in writing after which Smart Script tidies.
  static const tidyDelay = Duration(milliseconds: 1200);

  /// Gap between selected items and their frame, and size of its corner grip.
  static const selectionPadding = 10.0;
  static const _gripRadius = 34.0;

  final DrawingRepository _repository;
  final String noteId;

  /// Fires for every pointer move, so only the live layers repaint.
  final ValueNotifier<int> live = ValueNotifier(0);

  /// Whether the pen or finger is down.
  final ValueNotifier<bool> writing = ValueNotifier(false);

  final laser = LaserTrail();

  DrawingTool _tool = DrawingTool.pen;
  ShapeKind _shapeKind = ShapeKind.arrow;
  bool _laserStays = false;
  StickerChoice _sticker = (text: '⭐', color: null);
  final _colors = {
    DrawingTool.pen: 0xFF1B1B1F,
    DrawingTool.ballpoint: 0xFF1D4ED8,
    DrawingTool.pencil: 0xFF4B5563,
    DrawingTool.highlighter: 0xFFFFD60A,
    DrawingTool.shape: 0xFF1D4ED8,
    DrawingTool.tape: 0xFFF97316,
    DrawingTool.laser: 0xFFFF1030,
    DrawingTool.text: 0xFF1B1B1F,
  };
  final _widths = <DrawingTool, double>{
    DrawingTool.pen: 3,
    DrawingTool.ballpoint: 2.5,
    DrawingTool.pencil: 3,
    DrawingTool.highlighter: 24,
    DrawingTool.shape: 3,
    DrawingTool.tape: 44,
    DrawingTool.laser: 6,
    DrawingTool.eraser: 28,
  };

  int _page = 0;
  List<PageItem> _items = const [];
  Set<String> _savedIds = {};
  final _undo = <_Edit>[];
  final _redo = <_Edit>[];
  bool _busy = false;
  bool _disposed = false;
  Future<void> _saveQueue = Future.value();

  _Gesture _gesture = _Gesture.none;
  final _activePoints = <StrokePoint>[];
  final _erased = <Stroke>[];

  /// What is left of lines that were partly erased in this gesture.
  final _pieces = <String, Stroke>{};
  EraserMode _eraserMode = EraserMode.stroke;
  Offset _start = Offset.zero;
  Offset _end = Offset.zero;
  final _lassoPoints = <Offset>[];

  Set<String> _selectedIds = const {};
  Rect? _selectionBounds;
  double _dragScale = 1;
  Offset _dragDelta = Offset.zero;
  List<PageItem> _clipboard = const [];

  /// Tidies writing after a pause and lets a line through a word delete it.
  bool _smartScript = false;
  Timer? _tidyTimer;
  final _untidied = <String>{};

  /// Called when the text tool taps the page, with the block under it if any.
  void Function(Offset position, PageBlock? block)? onTextTap;

  // Cached so painters can compare lists by identity.
  List<PageItem> _restingContent = const [];
  List<PageImage> _restingImages = const [];
  List<PageItem> _selection = const [];

  DrawingTool get tool => _tool;
  ShapeKind get shapeKind => _shapeKind;
  StickerChoice get sticker => _sticker;
  int get page => _page;
  List<PageItem> get items => _items;
  Iterable<Stroke> get strokes => _items.whereType<Stroke>();

  /// Items that are not selected; the selection is drawn on its own layer.
  List<PageItem> get restingContent => _restingContent;
  List<PageImage> get restingImages => _restingImages;

  List<PageItem> get selection => _selection;
  bool get hasSelection => _selection.isNotEmpty;
  bool get canPaste => _clipboard.isNotEmpty;
  double get dragScale => _dragScale;
  Offset get dragDelta => _dragDelta;

  /// Fixed point of a resize.
  Offset get dragOrigin => _selectionBounds?.topLeft ?? Offset.zero;

  /// The selection's frame, following the finger.
  Rect? get selectionFrame {
    final bounds = _selectionBounds;
    if (bounds == null) return null;
    return (bounds.topLeft + _dragDelta & bounds.size * _dragScale).inflate(
      selectionPadding,
    );
  }

  List<Offset> get lassoPoints => _lassoPoints;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  bool get isActive => _gesture != _Gesture.none;

  /// Whether choosing an ink does something right now.
  bool get takesInk => switch (_tool) {
    DrawingTool.eraser || DrawingTool.sticker => false,
    DrawingTool.lasso => hasSelection,
    _ => true,
  };

  int? get color => _colors[_tool];
  int get laserColor => _colors[DrawingTool.laser]!;
  double get laserWidth => _widths[DrawingTool.laser]!;
  double get width => _widths[_tool] ?? 0;

  bool get hasUnsavedChanges =>
      !setEquals(_items.map((i) => i.id).toSet(), _savedIds);

  /// The stroke or shape being drawn right now, if any.
  Stroke? get activeStroke => switch (_gesture) {
    _Gesture.ink when _activePoints.isNotEmpty => _buildStroke('active'),
    _Gesture.shape when _start != _end => _buildStroke('active'),
    _ => null,
  };

  set tool(DrawingTool value) {
    _tool = value;
    _select(const []);
    notifyListeners();
  }

  set shapeKind(ShapeKind value) {
    _shapeKind = value;
    notifyListeners();
  }

  set sticker(StickerChoice value) {
    _sticker = value;
    _tool = DrawingTool.sticker;
    notifyListeners();
  }

  EraserMode get eraserMode => _eraserMode;
  set eraserMode(EraserMode value) {
    _eraserMode = value;
    notifyListeners();
  }

  /// Circle that is being rubbed out right now, if any.
  ({Offset center, double radius})? get eraserCircle =>
      _gesture == _Gesture.erase
      ? (center: _end, radius: _widths[DrawingTool.eraser]! / 2)
      : null;

  /// Whether laser ink is kept on the page instead of fading.
  bool get laserStays => _laserStays;
  set laserStays(bool value) {
    _laserStays = value;
    notifyListeners();
  }

  /// Colour of [tool], whichever tool is in use.
  int? colorOf(DrawingTool tool) => _colors[tool];

  /// Sets the ink of the current tool, or recolours a selection.
  set color(int? value) {
    if (value == null) return;
    if (_tool == DrawingTool.lasso) {
      _recolorSelection(value);
      return;
    }
    if (_tool == DrawingTool.eraser) _tool = DrawingTool.pen;
    _colors[_tool] = value;
    notifyListeners();
  }

  set width(double value) {
    _widths[_tool] = value;
    notifyListeners();
  }

  /// Swaps the default ink so it stays visible on [dark] or light paper.
  void adaptInkTo({required bool dark}) {
    const black = 0xFF1B1B1F;
    const white = 0xFFFFFFFF;
    if (_colors[DrawingTool.pen] == (dark ? black : white)) {
      _colors[DrawingTool.pen] = dark ? white : black;
      notifyListeners();
    }
  }

  // ---- Pages

  /// Saves the current page, then shows [page].
  Future<void> openPage(int page) => _whileBusy(() async {
    await save();
    await _load(page);
  });

  /// Deletes the visible page and shows its neighbour. [updated] is the page
  /// setup without it.
  Future<void> deletePage(DrawingDocument updated) => _whileBusy(() async {
    await save();
    await _repository.deletePage(noteId, _page, updated);
    await _load(_page.clamp(0, updated.pageCount - 1));
  });

  /// Moves a page and keeps showing the same one, wherever it ends up.
  Future<void> movePage(int from, int to, DrawingDocument updated) =>
      _whileBusy(() async {
        await save();
        await _repository.movePage(noteId, from, to, updated);
        final shown = _page == from
            ? to
            : _page > from && _page <= to
            ? _page - 1
            : _page < from && _page >= to
            ? _page + 1
            : _page;
        await _load(shown);
      });

  /// Ignores ink while pages are swapped, so no stroke lands on a page that is
  /// about to disappear.
  Future<void> _whileBusy(Future<void> Function() action) async {
    if (_busy) return;
    if (isActive) pointerCancel();
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _load(int page) async {
    final items = await _repository.getPage(noteId, page);
    if (_disposed) return;
    _page = page;
    _items = items;
    _savedIds = items.map((i) => i.id).toSet();
    _undo.clear();
    _redo.clear();
    _untidied.clear();
    _revealed = const {};
    _select(const []);
    notifyListeners();
  }

  // ---- Pointer input, in page coordinates

  void pointerDown(Offset position, double pressure, {bool erase = false}) {
    if (_busy) return;
    _tidyTimer?.cancel();
    if (erase) _select(const []);
    _gesture = erase
        ? _Gesture.erase
        : switch (_tool) {
            DrawingTool.eraser => _Gesture.erase,
            DrawingTool.laser when !_laserStays => _Gesture.laser,
            DrawingTool.shape || DrawingTool.tape => _Gesture.shape,
            DrawingTool.text || DrawingTool.sticker => _Gesture.tap,
            DrawingTool.lasso => _lassoGestureAt(position),
            _ => _Gesture.ink,
          };
    writing.value = true;
    _start = _end = _onPage(position);
    switch (_gesture) {
      case _Gesture.ink:
        _addPoint(position, pressure);
      case _Gesture.erase:
        _eraseAt(position);
      case _Gesture.laser:
        laser.add(position, startsLine: true);
      case _Gesture.lasso:
        _select(const []);
        _lassoPoints.add(position);
        notifyListeners();
      case _Gesture.shape ||
          _Gesture.tap ||
          _Gesture.move ||
          _Gesture.resize ||
          _Gesture.none:
        break;
    }
  }

  void pointerMove(Offset position, double pressure) {
    switch (_gesture) {
      case _Gesture.ink:
        _addPoint(position, pressure);
      case _Gesture.erase:
        _eraseAt(position);
      case _Gesture.laser:
        laser.add(position, startsLine: false);
      case _Gesture.lasso:
        _lassoPoints.add(position);
        live.value++;
      case _Gesture.shape:
        _end = _onPage(position);
        live.value++;
      case _Gesture.move:
        _dragDelta = _keepOnPage(_selectionBounds!, position - _start);
        live.value++;
      case _Gesture.resize:
        _dragScale = _resizeScale(position);
        live.value++;
      case _Gesture.tap || _Gesture.none:
        break;
    }
  }

  void pointerUp() {
    final tapped = _gesture == _Gesture.tap;
    switch (_gesture) {
      case _Gesture.shape
          when _tool == DrawingTool.tape && (_end - _start).distance < 12:
        _toggleTape(_start);
      case _Gesture.ink || _Gesture.shape:
        final stroke = activeStroke?.copy(id: _newId.v4());
        if (stroke != null) _addStroke(stroke);
      case _Gesture.erase:
        if (_erased.isNotEmpty) {
          _record(_Edit(added: [..._pieces.values], removed: List.of(_erased)));
        }
      case _Gesture.lasso:
        _finishLasso();
      case _Gesture.move || _Gesture.resize:
        _finishDrag();
      case _Gesture.laser || _Gesture.tap || _Gesture.none:
        break;
    }
    _resetGesture();
    if (tapped && _tool == DrawingTool.sticker) {
      _placeSticker(_start);
    } else if (tapped) {
      final block = _items.whereType<PageBlock>().where(
        (b) => b.isHit(_start, 6),
      );
      onTextTap?.call(_start, block.lastOrNull);
    }
  }

  /// Keeps the tool selected, so several stickers can follow each other.
  void _placeSticker(Offset center) {
    final sticker = PageSticker.at(center, _sticker);
    _commit(
      added: [
        sticker.copy(
          id: _newId.v4(),
          seq: _nextSeq,
          delta: _keepOnPage(sticker.bounds, Offset.zero),
        ),
      ],
    );
    notifyListeners();
  }

  /// Drops the gesture in progress, e.g. when it turns into a pinch.
  void pointerCancel() {
    if (_erased.isNotEmpty) {
      _setItems(_merge(_without(_items, [..._pieces.values]), _erased));
    }
    _resetGesture();
  }

  // ---- Tape

  Set<String> _revealed = const {};

  /// Tapes lifted for now. Not saved: every visit starts covered.
  Set<String> get revealedTapes => _revealed;

  Iterable<Stroke> get tapes => strokes.where((s) => s.tool == StrokeTool.tape);

  void _toggleTape(Offset position) {
    final id = tapes.where((t) => t.isHit(position, 4)).lastOrNull?.id;
    if (id == null) return;
    _revealed = _revealed.contains(id)
        ? _revealed.difference({id})
        : {..._revealed, id};
  }

  bool get allTapesRevealed => tapes.every((t) => _revealed.contains(t.id));

  void toggleAllTapes() {
    _revealed = allTapesRevealed ? const {} : tapes.map((t) => t.id).toSet();
    notifyListeners();
  }

  // ---- Smart Script

  bool get smartScript => _smartScript;
  set smartScript(bool value) {
    _smartScript = value;
    if (!value) {
      _tidyTimer?.cancel();
      _untidied.clear();
    }
    notifyListeners();
  }

  void _addStroke(Stroke stroke) {
    final crossedOut = _smartScript
        ? SmartScript.crossedOut(stroke, strokes)
        : const <Stroke>[];
    // The mark is its own undo step: if it was meant as ink, one undo brings
    // back both the word and the line.
    _commit(added: [stroke]);
    if (crossedOut.isNotEmpty) {
      _commit(removed: [...crossedOut, stroke]);
      return;
    }
    if (_smartScript && isWriting(stroke)) {
      _untidied.add(stroke.id);
      _scheduleTidy();
    }
  }

  void _scheduleTidy() {
    _tidyTimer?.cancel();
    if (_untidied.isNotEmpty) _tidyTimer = Timer(tidyDelay, tidyRecent);
  }

  /// Tidies what was written since the last pause.
  void tidyRecent() {
    if (isActive || _busy) return;
    final recent = {..._untidied};
    _untidied.clear();
    _replacePoints(SmartScript.tidy(strokes, recent));
  }

  /// Tidies the selected writing, whether or not Smart Script is on.
  void tidySelection() {
    if (isActive || _busy) return;
    final chosen = _selection.whereType<Stroke>();
    final selected = _selectedIds;
    final ids = _replacePoints(
      SmartScript.tidy(chosen, chosen.map((s) => s.id).toSet()),
    );
    final now = {for (final id in selected) ids[id] ?? id};
    _select(_items.where((i) => now.contains(i.id)).toList());
    notifyListeners();
  }

  /// Returns the new id of each replaced stroke.
  Map<String, String> _replacePoints(Map<String, List<StrokePoint>> points) {
    if (points.isEmpty) return const {};
    final removed = strokes.where((s) => points.containsKey(s.id)).toList();
    final ids = {for (final s in removed) s.id: _newId.v4()};
    _commit(
      removed: removed,
      added: [
        for (final s in removed) s.withPoints(points[s.id]!, id: ids[s.id]!),
      ],
    );
    notifyListeners();
    return ids;
  }

  // ---- Selection

  void copySelection() {
    if (!hasSelection) return;
    _clipboard = _selection;
    notifyListeners();
  }

  /// Pastes onto the visible page, which may differ from where it was copied.
  void paste() => insert(_clipboard, nudge: const Offset(30, 30));

  void duplicateSelection() => insert(_selection, nudge: const Offset(30, 30));

  void deleteSelection() {
    if (!hasSelection || isActive || _busy) return;
    final removed = _selection;
    _select(const []);
    _commit(removed: removed);
    notifyListeners();
  }

  /// Adds copies of [items] on top and leaves them selected.
  void insert(List<PageItem> items, {Offset nudge = Offset.zero}) {
    if (items.isEmpty || isActive || _busy) return;
    final delta = _keepOnPage(_boundsOf(items), nudge);
    final top = _nextSeq;
    final added = [
      for (final (i, item) in items.indexed)
        item.copy(id: _newId.v4(), seq: top + i, delta: delta),
    ];
    _tool = DrawingTool.lasso;
    _commit(added: added);
    _select(added);
    notifyListeners();
  }

  /// Swaps [old] for [replacement], as one undo step.
  void replace(List<PageItem> old, PageItem replacement) {
    if (isActive || _busy) return;
    final added = replacement.copy(id: _newId.v4(), seq: _nextSeq);
    _tool = DrawingTool.lasso;
    _commit(removed: old, added: [added]);
    _select([added]);
    notifyListeners();
  }

  /// Places a stored picture in the middle of the page.
  void insertImage(String assetId, Size pixels) {
    const page = DrawingPage.size;
    final fit = applyFit(pixels, Size(page.width * 0.6, page.height * 0.5));
    insert([
      PageImage(
        id: '',
        seq: 0,
        assetId: assetId,
        bounds: Rect.fromCenter(
          center: Offset(page.width / 2, page.height * 0.4),
          width: fit.width,
          height: fit.height,
        ),
      ),
    ]);
  }

  @visibleForTesting
  static Size applyFit(Size size, Size box) {
    final scale = math.min(box.width / size.width, box.height / size.height);
    return size * scale;
  }

  _Gesture _lassoGestureAt(Offset position) {
    final frame = selectionFrame;
    if (frame == null) return _Gesture.lasso;
    if ((position - frame.bottomRight).distance <= _gripRadius) {
      return _Gesture.resize;
    }
    return frame.contains(position) ? _Gesture.move : _Gesture.lasso;
  }

  void _finishLasso() {
    final path = Path()..addPolygon(_lassoPoints, true);
    if (path.getBounds().longestSide < 12) {
      // A tap picks the topmost item, photos last because they lie underneath.
      final hits = _items.where((i) => i.isHit(_lassoPoints.first, 10));
      final hit =
          hits.where((i) => i is! PageImage).lastOrNull ??
          hits.whereType<PageImage>().lastOrNull;
      _select([?hit]);
    } else {
      _select(_items.where((i) => i.isInside(path)).toList());
    }
  }

  void _finishDrag() {
    if (_dragScale == 1 && _dragDelta == Offset.zero) return;
    final removed = _selection;
    final added = [
      for (final item in removed)
        item.copy(
          id: _newId.v4(),
          scale: _dragScale,
          origin: dragOrigin,
          delta: _dragDelta,
        ),
    ];
    _commit(added: added, removed: removed);
    _select(added);
  }

  void _recolorSelection(int value) {
    if (isActive || _busy) return;
    final removed = <PageItem>[], added = <PageItem>[], kept = <PageItem>[];
    for (final item in _selection) {
      final copy = item.recolored(id: _newId.v4(), color: value);
      if (copy == null) {
        kept.add(item);
      } else {
        removed.add(item);
        added.add(copy);
      }
    }
    if (added.isEmpty) return;
    _commit(added: added, removed: removed);
    _select([...kept, ...added]);
    notifyListeners();
  }

  void _select(List<PageItem> items) {
    _selectedIds = items.map((i) => i.id).toSet();
    _selectionBounds = items.isEmpty ? null : _boundsOf(items);
    _dragScale = 1;
    _dragDelta = Offset.zero;
    _refreshLayers();
  }

  double _resizeScale(Offset position) {
    final bounds = _selectionBounds!;
    const page = DrawingPage.size;
    final grip = bounds.bottomRight - bounds.topLeft;
    if (grip.distance < 1) return 1;
    final wanted = (position - bounds.topLeft).distance / grip.distance;
    // Must still fit on the page, and stay large enough to grab again.
    final most = math.min(
      (page.width - bounds.left) / math.max(bounds.width, 1),
      (page.height - bounds.top) / math.max(bounds.height, 1),
    );
    final least = math.min(1.0, 24 / bounds.longestSide);
    return wanted.clamp(least, math.max(most, least));
  }

  static Rect _boundsOf(List<PageItem> items) =>
      items.map((i) => i.bounds).reduce((a, b) => a.expandToInclude(b));

  static Offset _keepOnPage(Rect bounds, Offset delta) => Offset(
    _limit(delta.dx, -bounds.left, DrawingPage.size.width - bounds.right),
    _limit(delta.dy, -bounds.top, DrawingPage.size.height - bounds.bottom),
  );

  /// Long text can be taller than the page, which leaves no room to move.
  static double _limit(double value, double low, double high) =>
      value.clamp(low, math.max(low, high));

  static Offset _onPage(Offset p) => Offset(
    p.dx.clamp(0.0, DrawingPage.size.width),
    p.dy.clamp(0.0, DrawingPage.size.height),
  );

  // ---- Undo

  void undo() {
    if (_undo.isEmpty || isActive || _busy) return;
    _untidied.clear(); // Do not redo what was just undone.
    final edit = _undo.removeLast();
    _select(const []);
    _setItems(_merge(_without(_items, edit.added), edit.removed));
    _redo.add(edit);
    notifyListeners();
  }

  void redo() {
    if (_redo.isEmpty || isActive || _busy) return;
    final edit = _redo.removeLast();
    _select(const []);
    _setItems(_merge(_without(_items, edit.removed), edit.added));
    _undo.add(edit);
    notifyListeners();
  }

  void clearPage() {
    if (_items.isEmpty || isActive || _busy) return;
    _select(const []);
    _commit(removed: _items);
    notifyListeners();
  }

  void _commit({
    List<PageItem> added = const [],
    List<PageItem> removed = const [],
  }) {
    _setItems(_merge(_without(_items, removed), added));
    _record(_Edit(added: added, removed: removed));
  }

  void _record(_Edit edit) {
    _undo.add(edit);
    _redo.clear();
  }

  // ---- Saving

  /// Writes only what changed since the last save. Saves run one at a time.
  Future<void> save() {
    final result = _saveQueue.then((_) => _saveNow());
    _saveQueue = result.catchError((_) {});
    return result;
  }

  Future<void> _saveNow() async {
    final current = {for (final item in _items) item.id: item};
    final saved = _savedIds;
    final added = current.values.where((i) => !saved.contains(i.id)).toList();
    final removed = saved.where((id) => !current.containsKey(id)).toList();
    if (added.isEmpty && removed.isEmpty) return;
    await _repository.saveChanges(
      noteId,
      _page,
      added: added,
      removedIds: removed,
    );
    _savedIds = current.keys.toSet();
  }

  // ---- Helpers

  int get _nextSeq => _items.isEmpty ? 0 : _items.last.seq + 1;

  Stroke _buildStroke(String id) {
    final (tool, alpha) = switch (_tool) {
      DrawingTool.highlighter => (StrokeTool.highlighter, 0x66),
      DrawingTool.pencil => (StrokeTool.pencil, 0xB8),
      DrawingTool.ballpoint => (StrokeTool.ballpoint, 0xFF),
      DrawingTool.laser => (StrokeTool.neon, 0xFF),
      DrawingTool.shape => (StrokeTool.shape, 0xFF),
      DrawingTool.tape => (StrokeTool.tape, 0xFF),
      _ => (StrokeTool.pen, 0xFF),
    };
    return Stroke(
      id: id,
      seq: _nextSeq,
      tool: tool,
      color: (alpha << 24) | (_colors[_tool]! & 0xFFFFFF),
      width: width,
      points: switch (tool) {
        StrokeTool.shape => shapePoints(_shapeKind, _start, _end),
        StrokeTool.tape => shapePoints(ShapeKind.line, _start, _end),
        _ => List.of(_activePoints),
      },
    );
  }

  void _addPoint(Offset position, double pressure) {
    final p = _onPage(position);
    var smoothed = pressure.clamp(0.0, 1.0);
    if (_activePoints.isNotEmpty) {
      final last = _activePoints.last;
      if ((last.offset - p).distance < _minPointDistance) return;
      smoothed = last.pressure * 0.6 + smoothed * 0.4;
    }
    _activePoints.add(StrokePoint(p.dx, p.dy, smoothed));
    live.value++;
  }

  /// Erases ink only. Photos are deleted through the lasso, so rubbing out a
  /// remark never takes the picture with it.
  void _eraseAt(Offset position) {
    final radius = _widths[DrawingTool.eraser]! / 2;
    _end = position;
    live.value++;
    final hit = strokes.where((s) => s.isHit(position, radius)).toList();
    if (hit.isEmpty) return;
    final left = <Stroke>[
      if (_eraserMode == EraserMode.precise)
        for (final stroke in hit)
          for (final points in stroke.cut(position, radius))
            stroke.withPoints(points, id: _newId.v4()),
    ];
    for (final stroke in hit) {
      if (_pieces.remove(stroke.id) == null) _erased.add(stroke);
    }
    for (final piece in left) {
      _pieces[piece.id] = piece;
    }
    _untidied.removeAll(hit.map((s) => s.id));
    _setItems(_merge(_without(_items, hit), left));
    notifyListeners();
  }

  void _resetGesture() {
    writing.value = false;
    _gesture = _Gesture.none;
    _activePoints.clear();
    _erased.clear();
    _pieces.clear();
    _lassoPoints.clear();
    _dragScale = 1;
    _dragDelta = Offset.zero;
    live.value++;
    _scheduleTidy();
    notifyListeners();
  }

  void _setItems(List<PageItem> items) {
    _items = items;
    _refreshLayers();
  }

  void _refreshLayers() {
    final resting = _items.where((i) => !_selectedIds.contains(i.id));
    _restingContent = resting.where((i) => i is! PageImage).toList();
    _restingImages = resting.whereType<PageImage>().toList();
    _selection = _items.where((i) => _selectedIds.contains(i.id)).toList();
  }

  static List<PageItem> _without(List<PageItem> from, List<PageItem> remove) {
    final ids = remove.map((i) => i.id).toSet();
    return from.where((i) => !ids.contains(i.id)).toList();
  }

  static List<PageItem> _merge(List<PageItem> a, List<PageItem> b) =>
      [...a, ...b]..sort((x, y) => x.seq.compareTo(y.seq));

  @override
  void dispose() {
    _disposed = true;
    _tidyTimer?.cancel();
    live.dispose();
    writing.dispose();
    laser.dispose();
    super.dispose();
  }
}
