import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/paper_style.dart';
import '../domain/premium_ink.dart';
import '../domain/stroke.dart';

class PdfPageContent {
  const PdfPageContent({
    required this.paper,
    this.background,
    this.images = const [],
    this.strokes = const [],
  });

  final PaperStyle paper;
  final Uint8List? background;

  /// Photos, and typed blocks rendered as pictures: the pdf package cannot
  /// shape Hindi text itself.
  final List<(Rect, Uint8List)> images;
  final List<Stroke> strokes;
}

/// Vector PDF, one A4 sheet per page of ink.
Future<Uint8List> buildDrawingPdf({
  required String title,
  required List<PdfPageContent> pages,
}) {
  const format = PdfPageFormat.a4;
  final scale = format.width / DrawingPage.size.width;
  final document = pw.Document(title: title);
  pw.Widget layer(void Function(PdfGraphics) paint) => pw.CustomPaint(
    size: PdfPoint(format.width, format.height),
    painter: (canvas, _) => paint(canvas),
  );
  for (final page in pages) {
    document.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          children: [
            layer((canvas) => _paintPaper(canvas, page.paper, scale)),
            if (page.background case final Uint8List bytes)
              pw.Positioned.fill(
                child: pw.Image(
                  pw.MemoryImage(bytes),
                  fit: pw.BoxFit.contain,
                  alignment: pw.Alignment.topCenter,
                ),
              ),
            for (final (rect, bytes) in page.images)
              pw.Positioned(
                left: rect.left * scale,
                top: rect.top * scale,
                child: pw.Image(
                  pw.MemoryImage(bytes),
                  width: rect.width * scale,
                  height: rect.height * scale,
                  fit: pw.BoxFit.fill,
                ),
              ),
            layer((canvas) => _paintInk(canvas, page.strokes, scale)),
          ],
        ),
      ),
    );
  }
  return document.save();
}

void _paintPaper(PdfGraphics canvas, PaperStyle paper, double scale) {
  // PDF's origin is bottom-left.
  double x(double v) => v * scale;
  double y(double v) => PdfPageFormat.a4.height - v * scale;
  final art = PaperArt.of(paper);
  canvas
    ..setFillColor(PdfColor.fromInt(art.background))
    ..drawRect(0, 0, PdfPageFormat.a4.width, PdfPageFormat.a4.height)
    ..fillPath();
  for (final line in art.lines) {
    canvas
      ..setStrokeColor(PdfColor.fromInt(line.color))
      ..setLineWidth(line.width * scale)
      ..drawLine(x(line.from.dx), y(line.from.dy), x(line.to.dx), y(line.to.dy))
      ..strokePath();
  }
  canvas.setFillColor(PdfColor.fromInt(PaperArt.dotColor));
  for (final dot in art.dots) {
    const r = PaperArt.dotRadius;
    canvas
      ..drawEllipse(x(dot.dx), y(dot.dy), r * scale, r * scale)
      ..fillPath();
  }
}

/// PDF has no blur, so the neon glow becomes a few clear layers.
Iterable<Stroke> _flatLayers(Stroke stroke) => stroke.tool != StrokeTool.neon
    ? [stroke]
    : [
        for (final (width, alpha, core) in const [
          (4.0, 0x1C, false),
          (2.6, 0x38, false),
          (1.25, 0xFF, false),
          (0.45, 0xFF, true),
        ])
          Stroke(
            id: stroke.id,
            seq: stroke.seq,
            tool: StrokeTool.ballpoint,
            color: (alpha << 24) | (core ? 0xFFFFFF : stroke.color & 0xFFFFFF),
            width: stroke.width * width,
            points: stroke.points,
          ),
      ];

void _paintInk(PdfGraphics canvas, List<Stroke> strokes, double scale) {
  // PDF's origin is bottom-left.
  double x(double v) => v * scale;
  double y(double v) => PdfPageFormat.a4.height - v * scale;
  for (final stroke in strokes.expand(_flatLayers)) {
    canvas
      ..saveContext()
      ..setGraphicState(PdfGraphicState(opacity: (stroke.color >>> 24) / 255))
      ..setStrokeColor(PdfColor.fromInt(stroke.color | 0xFF000000))
      ..setLineCap(PdfLineCap.round)
      ..setLineJoin(PdfLineJoin.round);
    final segments = stroke.segments;
    final ink = PremiumInk.of(stroke.color);
    for (var i = 0; i < segments.length; i++) {
      final s = segments[i];
      final startsRun =
          i == 0 || ink != null || segments[i - 1].width != s.width;
      if (startsRun) {
        if (i > 0) canvas.strokePath();
        if (ink != null) {
          final color = ink.colorAt(s.control).toARGB32();
          canvas.setStrokeColor(PdfColor.fromInt(color));
        }
        canvas
          ..setLineWidth(s.width * scale)
          ..moveTo(x(s.from.dx), y(s.from.dy));
      }
      // Quadratic to cubic.
      final c1 = s.from + (s.control - s.from) * (2 / 3);
      final c2 = s.to + (s.control - s.to) * (2 / 3);
      canvas.curveTo(
        x(c1.dx),
        y(c1.dy),
        x(c2.dx),
        y(c2.dy),
        x(s.to.dx),
        y(s.to.dy),
      );
    }
    canvas
      ..strokePath()
      ..restoreContext();
  }
}
