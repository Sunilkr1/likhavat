import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:likhavat/core/database/app_database.dart';
import 'package:likhavat/features/backup/data/backup_service.dart';
import 'package:likhavat/features/drawing/application/drawing_pdf_exporter.dart';
import 'package:likhavat/features/drawing/data/asset_repository.dart';
import 'package:likhavat/features/drawing/data/pdf_page_renderer.dart';
import 'package:likhavat/features/drawing/domain/paper_style.dart';
import 'package:likhavat/features/drawing/domain/stroke.dart';
import 'package:likhavat/features/handwriting/data/ink_reader.dart';
import 'package:likhavat/features/notes/data/notes_repository.dart';
import 'package:likhavat/features/notes/domain/note.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Checks the parts that only exist on a real Android system.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('PDF pages are rendered; other files are refused', () async {
    final folder = await getTemporaryDirectory();
    final file = File('${folder.path}/sample.pdf');
    final page = PdfPageContent(
      paper: PaperStyle.grid,
      layers: [
        PdfInk(_stroke(0, const [Offset(100, 100), Offset(900, 1300)])),
      ],
    );
    await file.writeAsBytes(
      await buildDrawingPdf(title: 'x', pages: [page, page]),
    );
    const renderer = PdfPageRenderer();
    expect(await renderer.pageCount(file.path), 2);
    final jpeg = await renderer.renderPage(
      file.path,
      1,
      maxWidth: 1654,
      maxHeight: 2339,
    );
    final image = (await (await instantiateImageCodec(
      jpeg,
    )).getNextFrame()).image;
    expect(image.height, closeTo(2339, 3));
    await file.writeAsString('not a pdf');
    await expectLater(renderer.pageCount(file.path), throwsFormatException);
  });

  test('a single dot of ink is visible in a PDF', () async {
    final folder = await getTemporaryDirectory();
    final file = File('${folder.path}/dot.pdf');
    const at = Offset(400, 600);
    final dot = Stroke(
      id: 'dot',
      seq: 0,
      tool: StrokeTool.pen,
      color: 0xFF000000,
      width: 8,
      points: [_point(at)],
    );
    await file.writeAsBytes(
      await buildDrawingPdf(
        title: 'x',
        pages: [
          PdfPageContent(paper: PaperStyle.plain, layers: [PdfInk(dot)]),
        ],
      ),
    );
    final jpeg = await const PdfPageRenderer().renderPage(
      file.path,
      0,
      maxWidth: 1654,
      maxHeight: 2339,
    );
    final image = (await (await instantiateImageCodec(
      jpeg,
    )).getNextFrame()).image;
    final pixels = (await image.toByteData())!;
    final scale = image.width / DrawingPage.size.width;
    final x = (at.dx * scale).round();
    final y = (at.dy * scale).round();
    expect(pixels.getUint8((y * image.width + x) * 4), lessThan(90));
  });

  test('backup and restore work with Android SQLite', () async {
    final folder = await getTemporaryDirectory();
    final path = '${folder.path}/test.db';
    await databaseFactory.deleteDatabase(path);
    final database = await AppDatabase.open(databaseFactory, path);
    final notes = NotesRepository(database);
    final assets = AssetRepository(database);
    final note = await notes.create(NoteType.drawing);
    final photo = Uint8List.fromList(List.filled(5000000, 7));
    final asset = await assets.add(note.id, photo);
    final service = BackupService(database, () async => folder);
    final backup = await service.export();
    await notes.deleteForever(note.id);
    expect(await service.restore(backup.openRead()), 1);
    expect((await assets.read(asset)).length, photo.length);
    await backup.delete();
    await database.close();
  });

  test('handwriting is read after downloading the language', () async {
    const reader = InkReader();
    for (final language in InkLanguage.values) {
      if (!await reader.isReady(language)) await reader.download(language);
    }
    // Capital letters in strokes; each letter is 60 wide and 100 high.
    var seq = 0;
    Stroke at(double x, List<(double, double)> path) =>
        _stroke(seq++, [for (final (dx, dy) in path) Offset(x + dx, 100 + dy)]);
    List<Stroke> h(double x) => [
      at(x, const [(0, 0), (0, 100)]),
      at(x, const [(60, 0), (60, 100)]),
      at(x, const [(0, 50), (60, 50)]),
    ];
    List<Stroke> e(double x) => [
      at(x, const [(50, 0), (0, 0), (0, 100), (50, 100)]),
      at(x, const [(0, 50), (45, 50)]),
    ];
    Stroke l(double x) => at(x, const [(0, 0), (0, 100), (50, 100)]);
    Stroke o(double x) => at(x, [
      for (var i = 0; i <= 24; i++)
        (
          30 - 30 * math.sin(i * math.pi / 12),
          50 - 50 * math.cos(i * math.pi / 12),
        ),
    ]);
    final hello = await reader.read([
      ...h(100),
      ...e(190),
      l(270),
      l(350),
      o(430),
    ], InkLanguage.english);
    expect(hello, 'HELLO');

    // Loops are drawn as small diamonds, the headline last.
    List<Offset> path(List<(double, double)> points) => [
      for (final (x, y) in points) Offset(100 + x, 100 + y),
    ];
    final hindi = [
      _stroke(0, path([(0, 50), (45, 50)])),
      _stroke(1, path([(8, 50), (0, 58), (8, 66), (16, 58), (8, 50)])),
      _stroke(2, path([(45, 0), (45, 100)])),
      _stroke(3, path([(75, 0), (75, 100)])),
      _stroke(4, path([(105, 0), (105, 60), (150, 60)])),
      _stroke(5, path([(105, 60), (97, 68), (105, 76), (113, 68), (105, 60)])),
      _stroke(6, path([(150, 0), (150, 100)])),
      _stroke(7, path([(-15, 0), (170, 0)])),
    ];
    final readings = await reader.readLines(hindi, InkLanguage.hindi);
    expect(readings.single.first, 'नाम');
    expect(readings.single.length, greaterThan(1));
  }, timeout: const Timeout(Duration(minutes: 7)));
}

/// Fills the gaps between [corners], as a pen would.
Stroke _stroke(int seq, List<Offset> corners) => Stroke(
  id: '$seq',
  seq: seq,
  tool: StrokeTool.pen,
  color: 0xFF000000,
  width: 3,
  points: [
    for (var i = 1; i < corners.length; i++)
      for (var t = 0; t <= 10; t++)
        _point(Offset.lerp(corners[i - 1], corners[i], t / 10)!),
  ],
);

StrokePoint _point(Offset o) => StrokePoint(o.dx, o.dy);
