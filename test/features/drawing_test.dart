import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/core/database/app_database.dart';
import 'package:likhavat/features/drawing/application/drawing_controller.dart';
import 'package:likhavat/features/drawing/application/drawing_pdf_exporter.dart';
import 'package:likhavat/features/drawing/data/drawing_repository.dart';
import 'package:likhavat/features/drawing/domain/drawing_document.dart';
import 'package:likhavat/features/drawing/application/laser_trail.dart';
import 'package:likhavat/features/drawing/domain/paper_style.dart';
import 'package:likhavat/features/drawing/domain/stroke.dart';
import 'package:likhavat/features/notes/data/notes_repository.dart';
import 'package:likhavat/features/notes/domain/note.dart';

import '../support/test_database.dart';

void main() {
  late AppDatabase database;
  late DrawingRepository repository;
  late DrawingController controller;

  setUp(() async {
    database = await openTestDatabase();
    repository = DrawingRepository(database);
    final note = await NotesRepository(database).create(NoteType.drawing);
    controller = DrawingController(repository, note.id);
    await controller.openPage(0);
  });
  tearDown(() async {
    controller.dispose();
    await database.close();
  });

  void line(double y) {
    controller
      ..pointerDown(Offset(100, y), 0.5)
      ..pointerMove(Offset(200, y), 0.5)
      ..pointerMove(Offset(300, y), 0.9)
      ..pointerUp();
  }

  Future<int> savedOn(int page) async =>
      (await repository.getPage(controller.noteId, page)).length;

  test('points survive storage, including page corners', () {
    const points = [StrokePoint(0, 0, 0), StrokePoint(1000, 1414, 1)];
    final decoded = Stroke.decodePoints(Stroke.encodePoints(points));
    expect(decoded.last.offset, const Offset(1000, 1414));
    expect(decoded.last.pressure, 1);
  });

  test('erase, undo and redo stay in step with the database', () async {
    line(100);
    line(300);
    await controller.save();
    expect(await savedOn(0), 2);

    controller
      ..tool = DrawingTool.eraser
      ..pointerDown(const Offset(200, 100), 0.5)
      ..pointerUp();
    await controller.save();
    expect(await savedOn(0), 1);

    controller.undo();
    expect(controller.strokes.first.points.first.y, 100); // Paint order kept.
    await controller.save();
    expect(await savedOn(0), 2);

    controller.redo();
    expect(controller.strokes, hasLength(1));
  });

  test('cancelled gestures leave nothing behind', () {
    line(100);
    controller
      ..pointerDown(const Offset(1, 1), 0.5)
      ..pointerCancel()
      ..pointerDown(const Offset(200, 100), 0.5, erase: true)
      ..pointerCancel();
    expect(controller.strokes, hasLength(1));
    controller.undo();
    expect(controller.strokes, isEmpty);
  });

  test('changing page saves first; deleting a page shifts the rest', () async {
    line(100);
    await controller.openPage(1);
    line(100);
    line(200);
    await controller.openPage(0);
    expect(controller.strokes, hasLength(1));
    await controller.deletePage(const DrawingDocument());
    expect(controller.page, 0);
    expect(controller.strokes, hasLength(2));
  });

  test('laser ink fades and is never saved', () async {
    controller.tool = DrawingTool.laser;
    line(100);
    expect(controller.laser.points, hasLength(3));
    expect(controller.hasUnsavedChanges, isFalse);
    expect(controller.canUndo, isFalse);
    await Future<void>.delayed(LaserTrail.life * 1.1);
    controller.laser.prune();
    expect(controller.laser.points, isEmpty);
  });

  test('every page keeps its own paper', () {
    final document = const DrawingDocument()
        .addPage(PaperStyle.music)
        .setPaper(0, PaperStyle.graph);
    final decoded = DrawingDocument.decode(document.encode());
    expect(decoded.pages.map((p) => p.paper), [
      PaperStyle.graph,
      PaperStyle.music,
    ]);
    expect(decoded.removePage(0).pages.single.paper, PaperStyle.music);
    // Notes written with version 0.1.
    final old = DrawingDocument.decode('{"papers":["grid","dark"]}');
    expect(old.pages.last.paper, PaperStyle.dark);
  });

  test('exports a PDF, including single dots', () async {
    line(100);
    controller
      ..pointerDown(const Offset(50, 50), 0.5)
      ..pointerUp();
    final pdf = await buildDrawingPdf(
      title: 'हिंदी',
      pages: [
        for (final paper in PaperStyle.values)
          PdfPageContent(
            paper: paper,
            layers: [for (final stroke in controller.strokes) PdfInk(stroke)],
          ),
      ],
    );
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
  });
}
