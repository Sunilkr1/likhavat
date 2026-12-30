import 'dart:math' as math;
import 'dart:ui';

import 'stroke.dart';

enum ShapeKind {
  line('Straight line'),
  arrow('Arrow'),
  square('Square'),
  rectangle('Rectangle'),
  circle('Circle'),
  oval('Oval'),
  triangle('Triangle');

  const ShapeKind(this.label);
  final String label;
}

/// Outline of a shape dragged from [start] to [end], as one polyline.
List<StrokePoint> shapePoints(ShapeKind kind, Offset start, Offset end) {
  final box = Rect.fromPoints(
    start,
    kind == ShapeKind.square || kind == ShapeKind.circle
        ? _equalSides(start, end)
        : end,
  );
  final offsets = switch (kind) {
    ShapeKind.line => [start, _snap(start, end)],
    ShapeKind.arrow => _arrow(start, _snap(start, end)),
    ShapeKind.square || ShapeKind.rectangle => [
      box.topLeft,
      box.topRight,
      box.bottomRight,
      box.bottomLeft,
      box.topLeft,
    ],
    ShapeKind.triangle => [
      box.topCenter,
      box.bottomRight,
      box.bottomLeft,
      box.topCenter,
    ],
    ShapeKind.circle || ShapeKind.oval => [
      for (var i = 0; i <= 72; i++)
        box.center +
            Offset(
              math.cos(i * math.pi / 36) * box.width / 2,
              math.sin(i * math.pi / 36) * box.height / 2,
            ),
    ],
  };
  return [for (final o in offsets) StrokePoint(o.dx, o.dy)];
}

/// The shorter side decides, so the shape never leaves the dragged box.
Offset _equalSides(Offset start, Offset end) {
  final d = end - start;
  final side = math.min(d.dx.abs(), d.dy.abs());
  return start + Offset(side * d.dx.sign, side * d.dy.sign);
}

/// Nearly level or upright lines become exactly so.
Offset _snap(Offset start, Offset end) {
  const tolerance = 0.07; // About 4 degrees.
  final d = end - start;
  if (d.dy.abs() <= d.dx.abs() * tolerance) return Offset(end.dx, start.dy);
  if (d.dx.abs() <= d.dy.abs() * tolerance) return Offset(start.dx, end.dy);
  return end;
}

List<Offset> _arrow(Offset start, Offset tip) {
  final angle = (tip - start).direction;
  final head = math.min(36.0, (tip - start).distance * 0.4);
  Offset wing(double turn) => tip - Offset.fromDirection(angle + turn, head);
  return [start, tip, wing(0.5), tip, wing(-0.5)];
}
