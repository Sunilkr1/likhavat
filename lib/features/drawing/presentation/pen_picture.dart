import 'package:material_ui/material_ui.dart';

import '../application/drawing_controller.dart';
import '../domain/premium_ink.dart';

/// Drawn pen of a tool, with its tip in the current ink. Fills its box; the
/// lower end is meant to be cut off by the toolbar.
class PenPicture extends StatelessWidget {
  const PenPicture({required this.tool, required this.color, super.key});

  static const size = Size(36, 70);

  final DrawingTool tool;
  final int color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: size, painter: _PenPainter(tool, color));
}

class _PenPainter extends CustomPainter {
  const _PenPainter(this.tool, this.color);
  final DrawingTool tool;
  final int color;

  static const _metal = LinearGradient(
    colors: [Color(0xFFCFCFD6), Color(0xFFFFFFFF), Color(0xFFB9B9C2)],
    stops: [0, 0.45, 1],
  );

  static Path _polygon(List<(double, double)> points) =>
      Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / PenPicture.size.width);
    final ink = Paint()
      ..color = Color(color)
      ..shader = PremiumInk.of(color)?.shader;
    final edge = Paint()
      ..color = const Color(0xFF9A9AA3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    void fill(Path path, Color color) =>
        canvas.drawPath(path, Paint()..color = color);
    void metal(Path path) => canvas
      ..drawPath(
        path,
        Paint()
          ..shader = _metal.createShader(const Rect.fromLTRB(9, 0, 27, 70)),
      )
      ..drawPath(path, edge);
    void barrel() {
      metal(Path()..addRect(const Rect.fromLTRB(9, 34, 27, 72)));
      canvas.drawRect(const Rect.fromLTRB(9, 42, 27, 46), ink);
    }

    switch (tool) {
      case DrawingTool.pen:
        fill(
          _polygon([(18, 4), (26, 24), (23, 35), (13, 35), (10, 24)]),
          const Color(0xFF5F636C),
        );
        canvas
          ..drawLine(
            const Offset(18, 5),
            const Offset(18, 22),
            Paint()
              ..color = Colors.white
              ..strokeWidth = 1.2,
          )
          ..drawCircle(const Offset(18, 23), 2, Paint()..color = Colors.white);
        barrel();
      case DrawingTool.ballpoint:
        metal(_polygon([(18, 5), (26, 34), (10, 34)]));
        canvas.drawPath(_polygon([(18, 5), (21, 16), (15, 16)]), ink);
        barrel();
      case DrawingTool.pencil:
        fill(_polygon([(18, 5), (27, 34), (9, 34)]), const Color(0xFFF0CFA0));
        canvas.drawPath(_polygon([(18, 5), (21.4, 16), (14.6, 16)]), ink);
        fill(
          Path()..addRect(const Rect.fromLTRB(9, 34, 27, 72)),
          const Color(0xFFF0AA1F),
        );
        fill(
          Path()..addRect(const Rect.fromLTRB(15, 34, 21, 72)),
          const Color(0xFFFFCF5A),
        );
      case DrawingTool.highlighter:
        canvas.drawPath(_polygon([(12, 12), (24, 6), (24, 21), (12, 21)]), ink);
        metal(_polygon([(11, 20), (25, 20), (27, 34), (9, 34)]));
        barrel();
      case DrawingTool.laser:
        canvas
          ..drawCircle(
            const Offset(18, 10),
            7,
            Paint()..color = Color(color).withValues(alpha: 0.25),
          )
          ..drawCircle(const Offset(18, 10), 3.2, ink);
        fill(
          _polygon([(14, 15), (22, 15), (27, 34), (9, 34)]),
          const Color(0xFF3A3A3F),
        );
        fill(
          Path()..addRect(const Rect.fromLTRB(9, 34, 27, 72)),
          const Color(0xFF55555C),
        );
      default: // Eraser
        fill(
          Path()..addRRect(
            RRect.fromLTRBAndCorners(
              9,
              9,
              27,
              34,
              topLeft: const Radius.circular(6),
              topRight: const Radius.circular(6),
            ),
          ),
          const Color(0xFFFF9C9C),
        );
        metal(Path()..addRect(const Rect.fromLTRB(9, 38, 27, 72)));
        fill(
          Path()..addRect(const Rect.fromLTRB(9, 31, 27, 39)),
          const Color(0xFF5B8DEF),
        );
    }
  }

  @override
  bool shouldRepaint(_PenPainter oldDelegate) =>
      oldDelegate.tool != tool || oldDelegate.color != color;
}
