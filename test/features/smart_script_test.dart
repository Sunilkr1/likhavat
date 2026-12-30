import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/core/database/app_database.dart';
import 'package:likhavat/features/drawing/application/drawing_controller.dart';
import 'package:likhavat/features/drawing/data/drawing_repository.dart';
import 'package:likhavat/features/drawing/domain/stroke.dart';
import 'package:likhavat/features/handwriting/domain/ink_layout.dart';
import 'package:likhavat/features/handwriting/domain/smart_script.dart';
import 'package:likhavat/features/notes/data/notes_repository.dart';
import 'package:likhavat/features/notes/domain/note.dart';

import '../support/test_database.dart';

var _seq = 0;

Stroke ink(List<Offset> path) => Stroke(
  id: 's${_seq++}',
  seq: _seq,
  tool: StrokeTool.pen,
  color: 0xFF000000,
  width: 3,
  points: [for (final p in path) StrokePoint(p.dx, p.dy)],
);

/// A round letter, 40 high.
Stroke letter(double x, double y) => ink([
  for (var i = 0; i <= 16; i++)
    Offset(
      x + 15 + 15 * math.cos(i * math.pi / 8),
      y + 20 + 20 * math.sin(i * math.pi / 8),
    ),
]);

/// Three words of three letters.
List<Stroke> writeLine(double y, {double slope = 0}) => [
  for (var word = 0; word < 3; word++)
    for (var i = 0; i < 3; i++)
      letter(100 + word * 180 + i * 38, y + slope * (word * 180 + i * 38)),
];

Stroke level(double left, double right, double y) =>
    ink([for (var x = left; x <= right; x += 5) Offset(x, y)]);

void main() {
  test('lines and words are found, also when slanted', () {
    final strokes = [...writeLine(100, slope: 0.12), ...writeLine(220)];
    final lines = splitIntoLines(strokes);
    expect(lines.map((l) => l.length), [9, 9]);
    expect(splitIntoWords(lines.first), hasLength(3));
  });

  test('a slanted line becomes level and keeps its letters', () {
    final strokes = writeLine(100, slope: 0.12);
    final tidy = SmartScript.tidy(strokes, strokes.map((s) => s.id).toSet());
    double centre(Stroke s) {
      final ys = tidy[s.id]!.map((p) => p.y);
      return (ys.reduce(math.min) + ys.reduce(math.max)) / 2;
    }

    expect(centre(strokes.first), closeTo(centre(strokes.last), 6));
    final xs = tidy[strokes.first.id]!.map((p) => p.x);
    expect(xs.reduce(math.max) - xs.reduce(math.min), greaterThan(26));
  });

  test('old lines are not touched again', () {
    final old = writeLine(100, slope: 0.12);
    final fresh = writeLine(300);
    final tidy = SmartScript.tidy([...old, ...fresh], {fresh.first.id});
    expect(
      tidy.keys.toSet().intersection(old.map((s) => s.id).toSet()),
      isEmpty,
    );
  });

  test('large drawings are left alone', () {
    final circle = ink([
      for (var i = 0; i <= 40; i++)
        Offset(400 + 200 * math.cos(i / 6), 400 + 200 * math.sin(i / 6)),
    ]);
    expect(SmartScript.tidy([circle], {circle.id}), isEmpty);
  });

  group('crossing out', () {
    final word = [letter(100, 100), letter(138, 100), letter(176, 100)];
    final next = letter(320, 100);
    List<Stroke> hit(Stroke mark) =>
        SmartScript.crossedOut(mark, [...word, next]);

    test('a line through the middle deletes that word only', () {
      expect(hit(level(95, 212, 122)), word);
    });

    test('a scribble deletes the word', () {
      expect(
        hit(
          ink([
            for (var i = 0; i < 9; i++)
              for (var t = 0; t < 10; t++)
                Offset(
                  95 + (i.isEven ? t : 9 - t) * 13,
                  102 + (i * 10 + t) * 0.4,
                ),
          ]),
        ),
        word,
      );
    });

    test('Hindi headline, underline and short bars are kept as ink', () {
      expect(hit(level(95, 212, 100)), isEmpty); // Headline on the letters.
      expect(hit(level(95, 212, 106)), isEmpty); // Headline drawn a bit low.
      expect(hit(level(95, 212, 138)), isEmpty); // Underline touching them.
      expect(hit(level(140, 170, 122)), isEmpty); // Bar in one letter.
    });

    test('headline under a matra is kept as ink', () {
      final matra = ink([const Offset(110, 75), const Offset(135, 100)]);
      final mark = level(95, 212, 101);
      expect(SmartScript.crossedOut(mark, [...word, matra]), isEmpty);
    });
  });

  test('in the editor: delete by line, one undo brings all back', () async {
    final AppDatabase database = await openTestDatabase();
    final note = await NotesRepository(database).create(NoteType.drawing);
    final c = DrawingController(DrawingRepository(database), note.id)
      ..smartScript = true;
    await c.openPage(0);
    void draw(Stroke s) {
      c.pointerDown(s.points.first.offset, 0.5);
      for (final p in s.points.skip(1)) {
        c.pointerMove(p.offset, 0.5);
      }
      c.pointerUp();
    }

    [letter(100, 100), letter(138, 100), letter(176, 100)].forEach(draw);
    draw(level(95, 212, 122));
    expect(c.strokes, isEmpty);
    c.undo();
    expect(c.strokes, hasLength(4)); // Word and line, if it was a mistake.

    writeLine(300, slope: 0.12).forEach(draw);
    final before = c.strokes.last.bounds.top;
    await Future<void>.delayed(DrawingController.tidyDelay * 1.2);
    expect((c.strokes.last.bounds.top - before).abs(), greaterThan(10));
    c.undo();
    expect(c.strokes.last.bounds.top, before);
    c.dispose();
    await database.close();
  });
}
