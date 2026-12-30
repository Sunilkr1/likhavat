import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../application/drawing_controller.dart';
import '../application/laser_trail.dart';
import '../domain/page_block.dart';
import '../domain/page_item.dart';
import '../domain/paper_style.dart';
import '../domain/premium_ink.dart';
import '../domain/stroke.dart';

/// Ink, typed text and tables. Photos are widgets, see `PageImagesLayer`.
void paintContent(Canvas canvas, PageItem item, {bool revealed = false}) =>
    switch (item) {
      Stroke() when revealed => paintStroke(canvas, item.withAlpha(0x30)),
      Stroke() => paintStroke(canvas, item),
      PageBlock() => item.paint(canvas),
      _ => null,
    };

/// Glow, colour and white-hot core: how much wider than the ink, how opaque
/// and how blurred each layer is.
const _neonLayers = <({double width, double alpha, double blur, bool core})>[
  (width: 4.2, alpha: 0.4, blur: 1.4, core: false),
  (width: 2.2, alpha: 0.6, blur: 0.5, core: false),
  (width: 1.25, alpha: 1, blur: 0, core: false),
  (width: 0.45, alpha: 1, blur: 0, core: true),
];

void _paintNeon(Canvas canvas, Stroke stroke) {
  final first = stroke.points.first.offset;
  final path = Path()..moveTo(first.dx, first.dy);
  for (final s in stroke.segments) {
    path.quadraticBezierTo(s.control.dx, s.control.dy, s.to.dx, s.to.dy);
  }
  final color = Color(stroke.color);
  for (final layer in _neonLayers) {
    final paint = Paint()
      ..color = (layer.core ? Colors.white : color).withValues(
        alpha: layer.alpha * color.a,
      )
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = stroke.width * layer.width;
    if (layer.blur > 0) {
      paint.maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        stroke.width * layer.blur,
      );
    }
    canvas.drawPath(path, paint);
  }
}

void paintStroke(Canvas canvas, Stroke stroke) {
  if (stroke.tool == StrokeTool.neon) return _paintNeon(canvas, stroke);
  final segments = stroke.segments;
  final paint = Paint()
    ..color = Color(stroke.color)
    ..shader = PremiumInk.of(stroke.color)?.shader
    ..style = PaintingStyle.stroke
    ..strokeCap = stroke.tool == StrokeTool.tape
        ? StrokeCap.butt
        : StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  if (stroke.points.length == 1) {
    canvas.drawCircle(
      stroke.points.single.offset,
      segments.single.width / 2,
      Paint()
        ..color = Color(stroke.color)
        ..shader = PremiumInk.of(stroke.color)?.shader,
    );
    return;
  }
  var path = Path();
  for (var i = 0; i < segments.length; i++) {
    final s = segments[i];
    if (i == 0 || segments[i - 1].width != s.width) {
      if (i > 0) canvas.drawPath(path, paint);
      paint.strokeWidth = s.width;
      path = Path()..moveTo(s.from.dx, s.from.dy);
    }
    path.quadraticBezierTo(s.control.dx, s.control.dy, s.to.dx, s.to.dy);
  }
  canvas.drawPath(path, paint);
}

void paintPaper(Canvas canvas, PaperStyle style, {double lineBoost = 1}) {
  final art = PaperArt.of(style);
  canvas.drawRect(
    Offset.zero & DrawingPage.size,
    Paint()..color = Color(art.background),
  );
  for (final line in art.lines) {
    canvas.drawLine(
      line.from,
      line.to,
      Paint()
        ..color = Color(line.color)
        ..strokeWidth = line.width * lineBoost,
    );
  }
  final dot = Paint()..color = const Color(PaperArt.dotColor);
  for (final center in art.dots) {
    canvas.drawCircle(center, PaperArt.dotRadius * lineBoost, dot);
  }
}

/// Scales page coordinates to whatever size it is given.
class PaperPainter extends CustomPainter {
  const PaperPainter(this.style, {this.lineBoost = 1});
  final PaperStyle style;

  /// Thickens lines so they stay visible in miniatures.
  final double lineBoost;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(size.width / DrawingPage.size.width);
    paintPaper(canvas, style, lineBoost: lineBoost);
  }

  @override
  bool shouldRepaint(PaperPainter oldDelegate) => oldDelegate.style != style;
}

class LaserPainter extends CustomPainter {
  LaserPainter(this.controller) : super(repaint: controller.laser);
  final DrawingController controller;

  @override
  void paint(Canvas canvas, Size size) {
    final points = controller.laser.points;
    if (points.isEmpty) return;
    final now = DateTime.now();
    final color = Color(controller.laserColor);
    final width = controller.laserWidth;
    // The tail gets thinner with age. Each layer is flattened before it is
    // blended, otherwise the joints between segments would show as beads.
    for (final layer in _neonLayers) {
      final blur = width * layer.blur;
      canvas.saveLayer(
        null,
        Paint()
          ..color = Colors.black.withValues(alpha: layer.alpha)
          ..imageFilter = blur > 0
              ? ImageFilter.blur(sigmaX: blur, sigmaY: blur)
              : null,
      );
      final paint = Paint()
        ..color = layer.core ? Colors.white : color
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < points.length; i++) {
        final point = points[i];
        final age = now.difference(point.time).inMilliseconds;
        final left = (1 - age / LaserTrail.life.inMilliseconds).clamp(0.0, 1.0);
        paint.strokeWidth = width * layer.width * math.sqrt(left);
        final from = point.startsLine || i == 0 ? point : points[i - 1];
        canvas.drawLine(from.offset, point.offset, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(LaserPainter oldDelegate) =>
      oldDelegate.controller != controller;
}

/// Scales page coordinates to whatever size it is given.
class ContentPainter extends CustomPainter {
  const ContentPainter(this.items, {this.revealed = const {}});
  final List<PageItem> items;

  /// Ids of tapes that were lifted.
  final Set<String> revealed;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(size.width / DrawingPage.size.width);
    for (final item in items) {
      paintContent(canvas, item, revealed: revealed.contains(item.id));
    }
  }

  @override
  bool shouldRepaint(ContentPainter oldDelegate) =>
      !identical(oldDelegate.items, items) ||
      !identical(oldDelegate.revealed, revealed);
}

class ActiveStrokePainter extends CustomPainter {
  ActiveStrokePainter(this.controller) : super(repaint: controller.live);
  final DrawingController controller;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = controller.activeStroke;
    if (stroke != null) paintStroke(canvas, stroke);
    if (controller.eraserCircle case (:final center, :final radius)) {
      canvas
        ..drawCircle(center, radius, Paint()..color = const Color(0x40FFFFFF))
        ..drawCircle(
          center,
          radius,
          Paint()
            ..color = const Color(0xFF6B7280)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }
  }

  @override
  bool shouldRepaint(ActiveStrokePainter oldDelegate) =>
      oldDelegate.controller != controller;
}

/// Lasso outline, the selected ink while it is dragged, and its frame.
class SelectionPainter extends CustomPainter {
  SelectionPainter(this.controller, this.color)
    : super(repaint: Listenable.merge([controller, controller.live]));

  final DrawingController controller;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    if (controller.lassoPoints.length > 1) {
      final outline = Path()..addPolygon(controller.lassoPoints, true);
      canvas
        ..drawPath(outline, Paint()..color = color.withValues(alpha: 0.12))
        ..drawPath(outline, line);
    }
    final frame = controller.selectionFrame;
    if (frame == null) return;
    final origin = controller.dragOrigin;
    final move = origin + controller.dragDelta;
    canvas
      ..save()
      ..translate(move.dx, move.dy)
      ..scale(controller.dragScale)
      ..translate(-origin.dx, -origin.dy);
    for (final item in controller.selection) {
      paintContent(canvas, item);
    }
    canvas
      ..restore()
      ..drawRect(frame, line)
      ..drawCircle(frame.bottomRight, 13, Paint()..color = color)
      ..drawCircle(frame.bottomRight, 6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(SelectionPainter oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.color != color;
}
