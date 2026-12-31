import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/paper_style.dart';
import '../domain/premium_ink.dart';
import '../domain/stroke.dart';

sealed class PdfLayer {
  const PdfLayer();
}

class PdfInk extends PdfLayer {
  const PdfInk(this.stroke);
  final Stroke stroke;
}

/// A photo, or a typed block rendered as a picture: the pdf package cannot
/// shape Hindi text itself.
class PdfPicture extends PdfLayer {
  const PdfPicture(this.area, this.bytes);
  final Rect area;
  final Uint8List bytes;
}

class PdfPageContent {
  const PdfPageContent({
    required this.paper,
    this.background,
    this.layers = const [],
  });

  final PaperStyle paper;
  final Uint8List? background;

  /// From bottom to top.
  final List<PdfLayer> layers;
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
            for (final item in page.layers)
              switch (item) {
                PdfPicture(:final area, :final bytes) => pw.Positioned(
                  left: area.left * scale,
                  top: area.top * scale,
                  child: pw.Image(
                    pw.MemoryImage(bytes),
                    width: area.width * scale,
                    height: area.height * scale,
                    fit: pw.BoxFit.fill,
                  ),
                ),
                PdfInk(:final stroke) => layer(
                  (canvas) => _paintInk(canvas, stroke, scale),
                ),
              },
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

void _paintInk(PdfGraphics canvas, Stroke ink, double scale) {
  // PDF's origin is bottom-left.
  double x(double v) => v * scale;
  double y(double v) => PdfPageFormat.a4.height - v * scale;
  for (final stroke in _flatLayers(ink)) {
    canvas
      ..saveContext()
      ..setGraphicState(PdfGraphicState(opacity: (stroke.color >>> 24) / 255))
      ..setStrokeColor(PdfColor.fromInt(stroke.color | 0xFF000000))
      ..setLineCap(
        stroke.tool == StrokeTool.tape ? PdfLineCap.butt : PdfLineCap.round,
      )
      ..setLineJoin(PdfLineJoin.round);
    final segments = stroke.segments;
    final premium = PremiumInk.of(stroke.color);
    if (stroke.points.length == 1) {
      // Many viewers draw nothing for a line without length.
      final dot = segments.single;
      final color = premium?.colorAt(dot.from).toARGB32() ?? stroke.color;
      final radius = dot.width / 2 * scale;
      canvas
        ..setFillColor(PdfColor.fromInt(color | 0xFF000000))
        ..drawEllipse(x(dot.from.dx), y(dot.from.dy), radius, radius)
        ..fillPath()
        ..restoreContext();
      continue;
    }
    for (var i = 0; i < segments.length; i++) {
      final s = segments[i];
      final startsRun =
          i == 0 || premium != null || segments[i - 1].width != s.width;
      if (startsRun) {
        if (i > 0) canvas.strokePath();
        if (premium != null) {
          final color = premium.colorAt(s.control).toARGB32();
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
