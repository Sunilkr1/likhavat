import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/fonts.dart';
import '../../drawing/application/drawing_pdf_exporter.dart';
import '../../drawing/application/drawing_providers.dart';
import '../../drawing/data/asset_repository.dart';
import '../../drawing/data/drawing_repository.dart';
import '../../drawing/domain/drawing_document.dart';
import '../../drawing/domain/page_block.dart';
import '../../drawing/domain/page_image.dart';
import '../../drawing/domain/stroke.dart';
import '../../drawing/presentation/drawing_painters.dart';
import '../../editor/application/markdown_controller.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/data/notes_repository.dart';
import '../../notes/domain/note.dart';

enum ExportFormat {
  pdf('PDF document', 'pdf', 'application/pdf'),
  png('Picture (PNG)', 'png', 'image/png'),
  txt('Plain text (TXT)', 'txt', 'text/plain');

  const ExportFormat(this.label, this.extension, this.mimeType);
  final String label;
  final String extension;
  final String mimeType;
}

class ExportedFile {
  const ExportedFile(this.name, this.bytes, this.format);
  final String name;
  final Uint8List bytes;
  final ExportFormat format;
}

final noteExporterProvider = Provider(
  (ref) => NoteExporter(
    ref.watch(notesRepositoryProvider),
    ref.watch(drawingRepositoryProvider),
    ref.watch(assetRepositoryProvider),
  ),
);

class NoteExporter {
  NoteExporter(this._notes, this._drawings, this._assets);

  final NotesRepository _notes;
  final DrawingRepository _drawings;
  final AssetRepository _assets;

  static const _margin = 80.0;
  static const _imageScale = 1.654; // A4 at about 200 dpi.

  static List<ExportFormat> formatsFor(NoteType type) => [
    ExportFormat.pdf,
    ExportFormat.png,
    if (type != NoteType.drawing) ExportFormat.txt,
  ];

  /// PDFs hold every page; a PNG holds only [page].
  Future<ExportedFile> export(
    String noteId,
    ExportFormat format, {
    int page = 0,
  }) async {
    final note = await _notes.getById(noteId);
    if (note == null) throw const FormatException('This note no longer exists');
    final bytes = switch ((note.type, format)) {
      (NoteType.drawing, ExportFormat.pdf) => await _drawingPdf(note),
      (NoteType.drawing, _) => await _drawingPng(note, page),
      (_, ExportFormat.pdf) => await _textPdf(note),
      (_, ExportFormat.png) => await _textPage(_TextPages(note), page),
      (_, ExportFormat.txt) => utf8.encode(
        '${note.title}\n\n${note.plainText}'.trim(),
      ),
    };
    return ExportedFile(
      '${_fileName(note)}.${format.extension}',
      bytes,
      format,
    );
  }

  static String _fileName(Note note) {
    final safe = note.title.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_');
    final name = safe.trim().isEmpty ? note.type.label : safe.trim();
    return name.characters.take(60).toString();
  }

  Future<Uint8List> _drawingPdf(Note note) async {
    final setups = DrawingDocument.decode(note.content).pages;
    return buildDrawingPdf(
      title: note.title,
      pages: [
        for (final (index, setup) in setups.indexed)
          await _pageContent(note.id, index, setup),
      ],
    );
  }

  Future<PdfPageContent> _pageContent(
    String noteId,
    int page,
    PageSetup setup,
  ) async {
    final items = await _drawings.getPage(noteId, page);
    return PdfPageContent(
      paper: setup.paper,
      background: switch (setup.backgroundId) {
        final String id => await _assets.read(id),
        _ => null,
      },
      layers: [
        // Photos lie below everything else, like on the screen.
        for (final image in items.whereType<PageImage>())
          PdfPicture(image.bounds, await _assets.read(image.assetId)),
        for (final item in items)
          if (item is Stroke)
            PdfInk(item)
          else if (item is PageBlock)
            PdfPicture(item.bounds.inflate(2), await _blockPng(item)),
      ],
    );
  }

  static Future<Uint8List> _blockPng(PageBlock block) {
    final area = block.bounds.inflate(2);
    return _render(
      (canvas) => block.paint(canvas..translate(-area.left, -area.top)),
      size: area.size,
      scale: _imageScale * 1.5,
    );
  }

  Future<Uint8List> _drawingPng(Note note, int page) async {
    final setup = DrawingDocument.decode(note.content).pages[page];
    final content = await _pageContent(note.id, page, setup);
    final background = switch (content.background) {
      final Uint8List bytes => await decodeImageFromList(bytes),
      _ => null,
    };
    final pictures = {
      for (final layer in content.layers.whereType<PdfPicture>())
        layer: await decodeImageFromList(layer.bytes),
    };
    try {
      return await _render((canvas) {
        paintPaper(canvas, content.paper);
        if (background != null) {
          paintImage(
            canvas: canvas,
            rect: Offset.zero & DrawingPage.size,
            image: background,
            fit: BoxFit.contain,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.medium,
          );
        }
        for (final layer in content.layers) {
          switch (layer) {
            case PdfInk(:final stroke):
              paintStroke(canvas, stroke);
            case PdfPicture(:final area):
              paintImage(
                canvas: canvas,
                rect: area,
                image: pictures[layer]!,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
              );
          }
        }
      });
    } finally {
      background?.dispose();
      for (final image in pictures.values) {
        image.dispose();
      }
    }
  }

  /// The pdf package cannot shape Hindi and other Indic scripts, so text pages
  /// are drawn by Flutter and placed in the PDF as sharp images.
  Future<Uint8List> _textPdf(Note note) async {
    final text = _TextPages(note);
    final document = pw.Document(title: note.title);
    for (var i = 0; i < text.pageCount; i++) {
      final image = pw.MemoryImage(await _textPage(text, i));
      document.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(image, fit: pw.BoxFit.fill),
        ),
      );
    }
    return document.save();
  }

  Future<Uint8List> _textPage(_TextPages text, int page) =>
      _render((canvas) => text.paint(canvas, page));

  static Future<Uint8List> _render(
    void Function(Canvas) paint, {
    Size size = DrawingPage.size,
    double scale = _imageScale,
  }) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder)..scale(scale));
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (size.width * scale).ceil(),
      (size.height * scale).ceil(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return data!.buffer.asUint8List();
  }
}

/// Lays a text note out once and splits it between lines into A4 pages.
class _TextPages {
  _TextPages(Note note) {
    const body = TextStyle(
      fontFamily: AppFonts.latin,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 24,
      height: 1.5,
      color: Color(0xFF1B1B1F),
    );
    _painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        children: [
          if (note.title.isNotEmpty)
            TextSpan(
              text: '${note.title}\n',
              style: body.copyWith(fontSize: 42, fontWeight: FontWeight.w700),
            ),
          markdownSpan(note.plainText, body),
        ],
      ),
    )..layout(maxWidth: DrawingPage.size.width - NoteExporter._margin * 2);
    var bottom = 0.0;
    for (final line in _painter.computeLineMetrics()) {
      if (bottom + line.height - _starts.last > _pageHeight &&
          bottom > _starts.last) {
        _starts.add(bottom);
      }
      bottom += line.height;
    }
  }

  static final _pageHeight = DrawingPage.size.height - NoteExporter._margin * 2;

  late final TextPainter _painter;

  /// Where each page begins within the laid-out text.
  final _starts = <double>[0];

  int get pageCount => _starts.length;

  void paint(Canvas canvas, int page) {
    canvas.drawRect(
      Offset.zero & DrawingPage.size,
      Paint()..color = Colors.white,
    );
    final start = _starts[page];
    final end = page + 1 < pageCount ? _starts[page + 1] : _painter.height;
    const margin = NoteExporter._margin;
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, margin, DrawingPage.size.width, end - start));
    _painter.paint(canvas, Offset(margin, margin - start));
    canvas.restore();
  }
}
