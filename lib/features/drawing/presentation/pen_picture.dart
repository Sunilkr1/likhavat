import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../application/drawing_controller.dart';
import '../domain/premium_ink.dart';

/// Line drawing of a pen, with its tip and the bar below in the current ink.
class PenPicture extends StatelessWidget {
  const PenPicture({required this.tool, required this.color, super.key});

  static const size = Size.square(34);

  final DrawingTool tool;
  final int color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: size,
    painter: _PenPainter(tool, color, Theme.of(context).colorScheme),
  );
}

class _PenPainter extends CustomPainter {
  const _PenPainter(this.tool, this.color, this.scheme);
  final DrawingTool tool;
  final int color;
  final ColorScheme scheme;

  Paint get _line => Paint()
    ..color = scheme.onSurface
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.7
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  static Path _polygon(List<(double, double)> points) =>
      Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);

  /// Straight part of the pen, [half] wide to each side of its axis.
  static Path _body(double half, double top, double bottom, [double end = 1]) =>
      Path()..addRRect(
        RRect.fromLTRBAndCorners(
          -half,
          top,
          half,
          bottom,
          bottomLeft: Radius.circular(end),
          bottomRight: Radius.circular(end),
        ),
      );

  @override
  void paint(Canvas canvas, Size size) {
    final outline = _line;
    if (tool != DrawingTool.eraser) {
      canvas.drawRRect(
        RRect.fromLTRBR(5, 30.5, 29, 33.5, const Radius.circular(2)),
        Paint()
          ..color = Color(color)
          ..shader = PremiumInk.of(color)?.shader,
      );
    }
    // Drawn upright with the tip at the top, then laid down to the lower left.
    canvas
      ..translate(size.width / 2, size.height / 2 - 2.5)
      ..scale(0.76)
      ..rotate(-math.pi * 0.75);
    final ink = Paint()
      ..color = Color(color)
      ..shader = PremiumInk.of(color)?.shader;
    void part(Path path) => canvas
      ..drawPath(path, Paint()..color = scheme.surfaceContainer)
      ..drawPath(path, outline);
    void inked(Path path) => canvas
      ..drawPath(path, ink)
      ..drawPath(path, outline);

    switch (tool) {
      case DrawingTool.pen:
        part(_polygon([(0, -18), (4.6, -8), (3, -3), (-3, -3), (-4.6, -8)]));
        canvas.drawLine(const Offset(0, -17), const Offset(0, -9), outline);
        part(_body(4, -3, 17, 3));
        inked(_body(4, -1, 3, 0));
      case DrawingTool.ballpoint:
        part(_body(1.6, 13, 18, 1.5));
        part(_polygon([(0, -18), (4, -8), (-4, -8)]));
        canvas.drawPath(_polygon([(0, -18), (1.7, -13.6), (-1.7, -13.6)]), ink);
        part(_body(4, -8, 14));
        inked(_body(4, -8, -2, 0));
        part(_body(1.1, 3, 12));
      case DrawingTool.pencil:
        part(_polygon([(0, -18), (4.2, -8), (-4.2, -8)]));
        canvas.drawPath(_polygon([(0, -18), (1.8, -13.6), (-1.8, -13.6)]), ink);
        part(_body(4.2, -8, 10, 0));
        canvas.drawLine(const Offset(0, -7), const Offset(0, 9), outline);
        part(_body(4.2, 10, 13, 0));
        part(_body(4.2, 13, 18, 3));
      case DrawingTool.highlighter:
        inked(_polygon([(-2.6, -14), (2.6, -18), (2.6, -9), (-2.6, -9)]));
        part(_polygon([(-3, -9), (3, -9), (5.4, -3), (-5.4, -3)]));
        part(_body(5.4, -3, 16, 3));
        inked(_body(5.4, 2, 9, 0));
      case DrawingTool.laser:
        final ray = Paint()
          ..color = Color(color)
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 6; i++) {
          final direction = Offset.fromDirection(i * math.pi / 3, 1);
          canvas.drawLine(
            const Offset(0, -13) + direction * 2.6,
            const Offset(0, -13) + direction * 5,
            ray,
          );
        }
        part(_polygon([(-1.8, -7), (1.8, -7), (4, -1), (-4, -1)]));
        part(_body(4, -1, 17, 3));
        inked(_body(1.2, 3, 7));
      default: // Eraser
        part(
          Path()..addRRect(
            RRect.fromLTRBR(-6.5, -12, 6.5, 12, const Radius.circular(3)),
          ),
        );
        part(_body(6.5, 0, 12, 3));
    }
  }

  @override
  bool shouldRepaint(_PenPainter oldDelegate) =>
      oldDelegate.tool != tool ||
      oldDelegate.color != color ||
      oldDelegate.scheme != scheme;
}
