import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/app/version.dart';
import 'package:likhavat/core/database/app_database.dart';
import 'package:likhavat/features/browser/domain/web_address.dart';
import 'package:likhavat/features/drawing/application/drawing_controller.dart';
import 'package:likhavat/features/drawing/application/drawing_pdf_exporter.dart';
import 'package:likhavat/features/drawing/application/pdf_importer.dart';
import 'package:likhavat/features/drawing/data/asset_repository.dart';
import 'package:likhavat/features/drawing/data/drawing_repository.dart';
import 'package:likhavat/features/drawing/data/pdf_page_renderer.dart';
import 'package:likhavat/features/drawing/domain/drawing_document.dart';
import 'package:likhavat/features/drawing/domain/page_block.dart';
import 'package:likhavat/features/drawing/domain/page_image.dart';
import 'package:likhavat/features/drawing/domain/paper_style.dart';
import 'package:likhavat/features/drawing/domain/shapes.dart';
import 'package:likhavat/features/drawing/domain/stroke.dart';
import 'package:likhavat/features/folders/data/folders_repository.dart';
import 'package:likhavat/features/folders/domain/folder.dart';
import 'package:likhavat/features/handwriting/data/ink_reader.dart';
import 'package:likhavat/features/handwriting/data/page_text_indexer.dart';
import 'package:likhavat/features/notes/domain/notes_filter.dart';
import 'package:likhavat/features/notes/data/notes_repository.dart';
import 'package:likhavat/features/notes/domain/note.dart';

import '../support/test_database.dart';

class _FakePdf extends PdfPageRenderer {
  const _FakePdf({this.failAt});
  final int? failAt;

  @override
  Future<int> pageCount(String path) async => 3;

  @override
  Future<Uint8List> renderPage(
    String path,
    int index, {
    required int maxWidth,
    required int maxHeight,
  }) async {
    if (index == failAt) throw const FormatException('broken');
    return Uint8List.fromList([index]);
  }
}

class _FakeReader extends InkReader {
  const _FakeReader();

  @override
  Future<bool> isReady(InkLanguage language) async =>
      language == InkLanguage.english;

  @override
  Future<String> read(Iterable<Stroke> strokes, InkLanguage language) async =>
      'photosynthesis';
}

void main() {
  late AppDatabase database;
  late DrawingRepository repository;
  late DrawingController c;

  setUp(() async {
    database = await openTestDatabase();
    repository = DrawingRepository(database);
    final note = await NotesRepository(database).create(NoteType.drawing);
    c = DrawingController(repository, note.id);
    await c.openPage(0);
  });
  tearDown(() async {
    c.dispose();
    await database.close();
  });

  void drag(List<Offset> path) {
    c.pointerDown(path.first, 0.5);
    for (final p in path.skip(1)) {
      c.pointerMove(p, 0.5);
    }
    c.pointerUp();
  }

  void line(double y) => drag([Offset(100, y), Offset(200, y), Offset(300, y)]);

  void lasso(Rect r) {
    c.tool = DrawingTool.lasso;
    drag([r.topLeft, r.topRight, r.bottomRight, r.bottomLeft]);
  }

  test('lasso selects only what is inside, and moving is undoable', () async {
    line(100);
    line(500);
    lasso(const Rect.fromLTRB(50, 50, 350, 150));
    expect(c.selection, hasLength(1));
    drag([const Offset(200, 100), const Offset(200, 160)]);
    expect(c.selection.single.bounds.top, 160);
    await c.save();
    expect((await repository.getPage(c.noteId, 0)).map((i) => i.bounds.top), [
      160,
      500,
    ]);
    c.undo();
    expect(c.items.first.bounds.top, 100);
  });

  test('nothing can be dragged or enlarged off the page', () {
    line(100);
    lasso(const Rect.fromLTRB(50, 50, 350, 150));
    drag([const Offset(200, 100), const Offset(-900, -900)]);
    expect(c.selection.single.bounds.topLeft, Offset.zero);
    final grip = c.selectionFrame!.bottomRight;
    drag([grip, grip + const Offset(5000, 5000)]);
    expect(c.selection.single.bounds.right, closeTo(1000, 0.1));
  });

  test('copy on one page, paste on another', () async {
    line(100);
    lasso(const Rect.fromLTRB(50, 50, 350, 150));
    c.copySelection();
    await c.openPage(1);
    expect(c.items, isEmpty);
    c.paste();
    expect(c.selection, hasLength(1));
    await c.openPage(0);
    expect(c.items, hasLength(1));
  });

  test('tap selects a photo; the eraser leaves it alone', () async {
    final asset = await AssetRepository(database)
        .add(c.noteId, Uint8List.fromList([1]));
    c.insertImage(asset, const Size(4000, 1000));
    final photo = c.items.single;
    expect(photo.bounds.width / photo.bounds.height, closeTo(4, 0.01));
    c.tool = DrawingTool.eraser;
    drag([photo.bounds.center, photo.bounds.center]);
    expect(c.items, hasLength(1));
    c.tool = DrawingTool.lasso;
    drag([photo.bounds.center, photo.bounds.center]);
    expect(c.selection.single, isA<PageImage>());
  });

  test('unused pictures are cleaned up, used ones stay', () async {
    final assets = AssetRepository(database);
    final used = await assets.add(c.noteId, Uint8List.fromList([1]));
    final background = await assets.add(c.noteId, Uint8List.fromList([2]));
    await assets.add(c.noteId, Uint8List.fromList([3]));
    c.insertImage(used, const Size(10, 10));
    await c.save();
    await assets.deleteUnused(c.noteId, {background});
    final left = await database.db.query('assets');
    expect(left.map((r) => r['id']).toSet(), {used, background});
  });

  test('shapes: a wobbly line is levelled, corners stay sharp', () {
    c
      ..tool = DrawingTool.shape
      ..shapeKind = ShapeKind.line;
    drag([const Offset(100, 100), const Offset(500, 110)]);
    expect(c.strokes.single.bounds.height, 0);
    c.shapeKind = ShapeKind.rectangle;
    drag([const Offset(100, 200), const Offset(300, 400)]);
    final box = c.strokes.last;
    expect(box.bounds, const Rect.fromLTRB(100, 200, 300, 400));
    expect(box.segments.first.to, const Offset(300, 200));
    drag([const Offset(5, 5)]);
    expect(c.strokes, hasLength(2));
  });

  test('typed text and tables are saved with the ink', () async {
    c.insert([
      PageText(
        id: '',
        seq: 0,
        position: const Offset(100, 100),
        width: 400,
        fontSize: 26,
        color: 0xFF000000,
        text: 'नमस्ते',
        link: 'https://example.com',
      ),
    ]);
    c.color = 0xFFFF0000;
    await c.save();
    final text = (await repository.getPage(c.noteId, 0)).single as PageText;
    expect((text.text, text.link), ('नमस्ते', 'https://example.com'));
    expect(text.color, 0xFFFF0000);
  });

  test('squares and circles have equal sides in every direction', () {
    c.tool = DrawingTool.shape;
    for (final kind in [ShapeKind.square, ShapeKind.circle]) {
      c.shapeKind = kind;
      drag([const Offset(500, 500), const Offset(300, 420)]);
      expect(c.strokes.last.bounds.width, closeTo(80, 0.01));
      expect(c.strokes.last.bounds.height, closeTo(80, 0.01));
    }
  });

  test('the precise eraser cuts a line; undo joins it again', () async {
    drag([const Offset(100, 100), const Offset(500, 100)]);
    final whole = c.strokes.single;
    c
      ..eraserMode = EraserMode.precise
      ..tool = DrawingTool.eraser
      ..pointerDown(const Offset(300, 90), 0.5);
    expect(c.eraserCircle?.radius, 14);
    c
      ..pointerMove(const Offset(300, 110), 0.5)
      ..pointerUp();
    expect(c.eraserCircle, isNull);
    expect(c.strokes, hasLength(2));
    expect(c.strokes.any((s) => s.isHit(const Offset(300, 100), 5)), isFalse);
    await c.save();
    expect(await repository.getPage(c.noteId, 0), hasLength(2));
    c.undo();
    expect(c.strokes.single.id, whole.id);
    c.redo();
    expect(c.strokes, hasLength(2));
    c
      ..pointerDown(const Offset(200, 100), 0.5)
      ..pointerCancel();
    expect(c.strokes, hasLength(2));
  });

  test('laser ink fades, or stays when asked to', () async {
    c.tool = DrawingTool.laser;
    drag([const Offset(100, 100), const Offset(300, 100)]);
    expect(c.strokes, isEmpty);
    c.laserStays = true;
    drag([const Offset(100, 100), const Offset(300, 100)]);
    await c.save();
    final ink = (await repository.getPage(c.noteId, 0)).single as Stroke;
    expect(ink.tool, StrokeTool.neon);
    final pdf = await buildDrawingPdf(
      title: 'x',
      pages: [
        PdfPageContent(paper: PaperStyle.plain, layers: [PdfInk(ink)]),
      ],
    );
    expect(pdf, isNotEmpty);
  });

  test('stickers are saved; only labels change colour', () async {
    c
      ..sticker = (text: 'Exam', color: 0xFF7C3AED)
      ..pointerDown(const Offset(990, 5), 0.5)
      ..pointerUp();
    expect(c.tool, DrawingTool.sticker);
    await c.save();
    final label = (await repository.getPage(c.noteId, 0)).single as PageSticker;
    expect((label.text, label.isLabel), ('Exam', true));
    expect(label.bounds.right, lessThanOrEqualTo(1000));
    expect(label.recolored(id: 'x', color: 0xFF000000)!.color, 0xFF000000);
    final emoji = PageSticker.at(Offset.zero, (text: '🐼', color: null));
    expect(emoji.recolored(id: 'x', color: 0xFF000000), isNull);
  });

  test('the address bar opens addresses and searches the rest', () {
    expect(addressOrSearch('example.com').host, 'example.com');
    final search = addressOrSearch('प्रकाश संश्लेषण & more');
    expect(search.host, 'www.google.com');
    expect(search.queryParameters['q'], 'प्रकाश संश्लेषण & more');
  });

  test('only web links are accepted', () {
    expect(parseWebLink('example.com/a').toString(), 'https://example.com/a');
    for (final bad in ['tel:123', 'intent://x.y', 'javascript:a.b', 'hello']) {
      expect(parseWebLink(bad), isNull, reason: bad);
    }
  });

  test('moving a page carries its content both ways', () async {
    var document = const DrawingDocument();
    for (final paper in [PaperStyle.grid, PaperStyle.music, PaperStyle.dark]) {
      document = document.addPage(paper);
    }
    for (var page = 0; page < 4; page++) {
      await c.openPage(page);
      line(100.0 + page);
    }
    Future<List<double>> order() async => [
      for (var i = 0; i < 4; i++)
        (await repository.getPage(c.noteId, i)).single.bounds.top - 100,
    ];
    document = document.movePage(3, 0);
    await c.movePage(3, 0, document);
    expect(await order(), [3, 0, 1, 2]);
    expect(c.page, 0); // Still showing the page that moved.
    await c.movePage(1, 3, document.movePage(1, 3));
    expect(await order(), [3, 1, 2, 0]);
    expect(c.page, 0);
  });

  test('a PDF becomes one page each; a failure leaves nothing', () async {
    final notes = NotesRepository(database);
    final assets = AssetRepository(database);
    final id = await PdfImporter(
      notes,
      assets,
      renderer: const _FakePdf(),
    ).import('x', title: 'Book');
    final note = (await notes.getById(id))!;
    final pages = DrawingDocument.decode(note.content).pages;
    expect(await assets.read(pages[2].backgroundId!), [2]);
    await expectLater(
      PdfImporter(
        notes,
        assets,
        renderer: const _FakePdf(failAt: 2),
      ).import('x', title: 'Bad'),
      throwsFormatException,
    );
    expect(await database.db.query('notes'), hasLength(2));
  });

  test(
    'tape covers on drag, lifts on tap, and is covered again later',
    () async {
      c.tool = DrawingTool.tape;
      drag([const Offset(100, 100), const Offset(300, 104)]);
      expect(c.tapes, hasLength(1));
      drag([const Offset(200, 100)]);
      expect(c.revealedTapes, {c.tapes.single.id});
      expect(c.tapes, hasLength(1));
      await c.openPage(0);
      expect(c.revealedTapes, isEmpty);
      c.toggleAllTapes();
      expect(c.allTapesRevealed, isTrue);
    },
  );

  test('typed text and handwriting become searchable', () async {
    line(100);
    c.insert([
      PageTable(
        id: '',
        seq: 0,
        position: const Offset(50, 300),
        width: 400,
        fontSize: 20,
        color: 0xFF000000,
        rows: const [
          ['रसायन', 'B'],
        ],
      ),
    ]);
    await c.save();
    final notes = NotesRepository(database);
    final indexer = PageTextIndexer(notes, repository, const _FakeReader());
    final before = (await notes.getById(c.noteId))!.updatedAt;
    await indexer.index(c.noteId, pageCount: 1, readInk: true);
    for (final word in ['रसायन', 'photosynthesis']) {
      final found = await notes.find(NotesFilter(query: word));
      expect(found, hasLength(1), reason: word);
    }
    expect((await notes.getById(c.noteId))!.updatedAt, before);
    await indexer.index(c.noteId, pageCount: 1, readInk: false);
    expect(await notes.find(const NotesFilter(query: 'photo')), isEmpty);
  });

  test('a folder keeps its colour and picture', () async {
    final folders = FoldersRepository(database);
    final id = await folders.create(
      'Bio',
      look: const FolderLook(color: 3, icon: '🐼'),
    );
    await folders.update(id, 'Biology', const FolderLook(color: 4, icon: '🔬'));
    final folder = (await folders.getAll()).single;
    expect(
      (folder.name, folder.look.color, folder.look.icon),
      ('Biology', 4, '🔬'),
    );
  });

  test('the version in Settings matches the build', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: $appVersion+'),
    );
  });
}
