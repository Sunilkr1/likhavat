import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/core/database/app_database.dart';
import 'package:likhavat/features/backup/data/backup_service.dart';
import 'package:likhavat/features/drawing/data/drawing_repository.dart';
import 'package:likhavat/features/drawing/data/asset_repository.dart';
import 'package:likhavat/features/drawing/domain/page_block.dart';
import 'package:likhavat/features/drawing/domain/page_image.dart';
import 'package:likhavat/features/drawing/domain/stroke.dart';
import 'package:likhavat/features/folders/data/folders_repository.dart';
import 'package:likhavat/features/notes/data/notes_repository.dart';
import 'package:likhavat/features/notes/domain/note.dart';

import '../support/test_database.dart';

void main() {
  late AppDatabase source;
  late String id;
  late Uint8List backup;

  BackupService serviceFor(AppDatabase database) =>
      BackupService(database, () async => Directory.systemTemp);

  setUp(() async {
    source = await openTestDatabase();
    final folder = await FoldersRepository(source).create('Study');
    final notes = NotesRepository(source, clock: () => DateTime(2026));
    id = (await notes.create(NoteType.drawing, folderId: folder)).id;
    await DrawingRepository(source).saveChanges(
      id,
      0,
      added: [
        Stroke(
          id: 's',
          seq: 0,
          tool: StrokeTool.pen,
          color: 0xFF000000,
          width: 3,
          points: const [StrokePoint(10, 20)],
        ),
      ],
      removedIds: const [],
    );
    final file = await serviceFor(source).export();
    backup = await file.readAsBytes();
    await file.delete();
  });
  tearDown(() => source.close());

  test('restores everything into an empty app, and only once', () async {
    await NotesRepository(source).deleteForever(id);
    await source.db.delete('folders');
    final service = serviceFor(source);
    expect(await service.restore(Stream.value(backup)), 1);
    expect((await NotesRepository(source).getById(id))!.folderId, isNotNull);
    expect(await DrawingRepository(source).getPage(id, 0), hasLength(1));
    expect(await service.restore(Stream.value(backup)), 0);
  });

  test('keeps a newer local edit', () async {
    final notes = NotesRepository(source, clock: () => DateTime(2099));
    await notes.updateContent(id, title: 'new', content: '', plainText: '');
    expect(await serviceFor(source).restore(Stream.value(backup)), 0);
    expect((await notes.getById(id))!.title, 'new');
  });

  test('rejects wrong or damaged files', () async {
    final service = serviceFor(source);
    for (final bad in [
      'hello',
      '[]',
      '{"format":"other"}',
      'SQLite format 3 but not really',
    ]) {
      await expectLater(
        service.restore(Stream.value(utf8.encode(bad))),
        throwsFormatException,
      );
    }
  });

  test('photos over 1 MB, typed blocks and PDF pages come back', () async {
    final assets = AssetRepository(source);
    final photo = Uint8List.fromList(List.generate(2500000, (i) => i % 251));
    final asset = await assets.add(id, photo);
    await DrawingRepository(source).saveChanges(
      id,
      0,
      added: [
        PageImage(
          id: 'p',
          seq: 1,
          assetId: asset,
          bounds: const Rect.fromLTWH(10, 10, 100, 80),
        ),
        PageTable(
          id: 't',
          seq: 2,
          position: const Offset(50, 300),
          width: 400,
          fontSize: 20,
          color: 0xFF000000,
          rows: const [
            ['नाम', 'Marks'],
            ['A', '9'],
          ],
        ),
      ],
      removedIds: const [],
    );
    final file = await serviceFor(source).export();
    await NotesRepository(source).deleteForever(id);
    expect(await source.db.query('asset_chunks'), isEmpty);
    expect(await serviceFor(source).restore(file.openRead()), 1);
    await file.delete();
    expect(await assets.read(asset), photo);
    final items = await DrawingRepository(source).getPage(id, 0);
    expect(items, hasLength(3));
    expect((items.last as PageTable).rows.first.first, 'नाम');
  });

  test('restores a JSON backup made by version 0.1', () async {
    final points = base64Encode(Stroke.encodePoints(const [StrokePoint(1, 2)]));
    final json = jsonEncode({
      'format': 'pad_notes_backup',
      'version': 1,
      'folders': [
        {'id': 'f', 'name': 'Old', 'created_at': 1},
      ],
      'notes': [
        {
          'id': 'old',
          'folder_id': 'f',
          'type': 'drawing',
          'title': 'पुराना',
          'content': '{"papers":["grid"]}',
          'plain_text': '',
          'color': 0,
          'is_pinned': 0,
          'is_favorite': 0,
          'created_at': 1,
          'updated_at': 1,
          'deleted_at': null,
        },
      ],
      'strokes': [
        {
          'id': 'olds',
          'note_id': 'old',
          'page': 0,
          'seq': 0,
          'tool': 'pen',
          'color': 1,
          'width': 2,
          'points': points,
        },
      ],
    });
    final service = serviceFor(source);
    expect(await service.restore(Stream.value(utf8.encode(json))), 1);
    expect(await DrawingRepository(source).getPage('old', 0), hasLength(1));
  });
}
