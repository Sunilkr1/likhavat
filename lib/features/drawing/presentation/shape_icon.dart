import 'package:material_ui/material_ui.dart';

import '../domain/shapes.dart';

/// A shape as it will be drawn, so the button shows exactly what you get.
class ShapeIcon extends StatelessWidget {
  const ShapeIcon(this.kind, {super.key});
  final ShapeKind kind;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(26, 24),
    painter: _ShapeIconPainter(kind, IconTheme.of(context).color!),
  );
}

class _ShapeIconPainter extends CustomPainter {
  const _ShapeIconPainter(this.kind, this.color);
  final ShapeKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = switch (kind) {
      ShapeKind.line || ShapeKind.arrow => const Rect.fromLTRB(3, 3, 23, 21),
      ShapeKind.rectangle => const Rect.fromLTRB(1, 5, 25, 19),
      ShapeKind.oval => const Rect.fromLTRB(1, 6, 25, 18),
      _ => const Rect.fromLTRB(4, 3, 22, 21),
    };
    final rising = kind == ShapeKind.line || kind == ShapeKind.arrow;
    final points = shapePoints(
      kind,
      rising ? box.bottomLeft : box.topLeft,
      rising ? box.topRight : box.bottomRight,
    );
    canvas.drawPath(
      Path()..addPolygon([for (final p in points) p.offset], false),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ShapeIconPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
