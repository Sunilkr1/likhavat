import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'page_item.dart';

enum StrokeTool {
  /// Fountain pen: width follows pressure.
  pen,
  ballpoint,
  pencil,
  highlighter,

  /// Laser ink that stays: a bright core with a glow around it.
  neon,

  /// Straight segments with sharp corners.
  shape,

  /// Opaque strip that hides answers until tapped.
  tape,
}

/// Fixed logical page (A4 ratio), so ink looks the same at any zoom, on any
/// screen and in the exported PDF.
abstract final class DrawingPage {
  static const size = Size(1000, 1414);
}

class StrokePoint {
  const StrokePoint(this.x, this.y, [this.pressure = 0.5]);
  final double x;
  final double y;

  /// 0..1
  final double pressure;

  Offset get offset => Offset(x, y);
}

/// One smoothed quadratic curve of a stroke.
class StrokeSegment {
  const StrokeSegment(this.from, this.control, this.to, this.width);
  final Offset from;
  final Offset control;
  final Offset to;
  final double width;
}

class Stroke extends PageItem {
  Stroke({
    required this.id,
    required this.seq,
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
  });

  factory Stroke.fromMap(Map<String, Object?> map) => Stroke(
    id: map['id']! as String,
    seq: map['seq']! as int,
    tool: StrokeTool.values.byName(map['tool']! as String),
    color: map['color']! as int,
    width: (map['width']! as num).toDouble(),
    points: decodePoints(map['points']! as Uint8List),
  );

  @override
  final String id;
  @override
  final int seq;
  final StrokeTool tool;

  /// ARGB
  final int color;
  final double width;
  final List<StrokePoint> points;

  late final List<StrokeSegment> segments = buildSegments(tool, width, points);

  @override
  late final Rect bounds = _bounds();

  Map<String, Object?> toMap({required String noteId, required int page}) => {
    'id': id,
    'note_id': noteId,
    'page': page,
    'seq': seq,
    'tool': tool.name,
    'color': color,
    'width': width,
    'points': encodePoints(points),
  };

  @override
  Stroke copy({
    required String id,
    int? seq,
    double scale = 1,
    Offset origin = Offset.zero,
    Offset delta = Offset.zero,
  }) => Stroke(
    id: id,
    seq: seq ?? this.seq,
    tool: tool,
    color: color,
    width: width * scale,
    points: scale == 1 && delta == Offset.zero
        ? points
        : [
            for (final p in points)
              StrokePoint(
                origin.dx + (p.x - origin.dx) * scale + delta.dx,
                origin.dy + (p.y - origin.dy) * scale + delta.dy,
                p.pressure,
              ),
          ],
  );

  /// Keeps this stroke's transparency.
  @override
  Stroke recolored({required String id, required int color}) => Stroke(
    id: id,
    seq: seq,
    tool: tool,
    color: (this.color & 0xFF000000) | (color & 0xFFFFFF),
    width: width,
    points: points,
  );

  Stroke withAlpha(int alpha) => Stroke(
    id: id,
    seq: seq,
    tool: tool,
    color: (alpha << 24) | (color & 0xFFFFFF),
    width: width,
    points: points,
  );

  Stroke withPoints(List<StrokePoint> points, {required String id}) => Stroke(
    id: id,
    seq: seq,
    tool: tool,
    color: color,
    width: width,
    points: points,
  );

  /// Selected when at least half of the stroke is inside.
  @override
  bool isInside(Path lasso) =>
      points.where((p) => lasso.contains(p.offset)).length * 2 >= points.length;

  @override
  bool isHit(Offset center, double radius) {
    final reach = radius + width / 2;
    if (!bounds.inflate(reach).contains(center)) return false;
    if (points.length == 1) {
      return (points.first.offset - center).distance <= reach;
    }
    for (var i = 1; i < points.length; i++) {
      final distance = _distanceToSegment(
        center,
        points[i - 1].offset,
        points[i].offset,
      );
      if (distance <= reach) return true;
    }
    return false;
  }

  /// The parts outside a circle. Tape always goes as a whole.
  List<List<StrokePoint>> cut(Offset center, double radius) {
    if (tool == StrokeTool.tape || points.length < 2) return const [];
    final reach = radius + width / 2;
    final parts = <List<StrokePoint>>[];
    var part = <StrokePoint>[];
    void add(StrokePoint p) {
      if ((p.offset - center).distance > reach) {
        part.add(p);
      } else if (part.isNotEmpty) {
        parts.add(part);
        part = [];
      }
    }

    // Extra points only where the line is near the circle: shapes and fast
    // writing have few of their own.
    const spacing = 3.0;
    add(points.first);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      final near =
          _distanceToSegment(center, a.offset, b.offset) <= reach + spacing;
      final steps = near
          ? ((b.offset - a.offset).distance / spacing).ceil()
          : 1;
      for (var n = 1; n < steps; n++) {
        final t = n / steps;
        add(
          StrokePoint(
            a.x + (b.x - a.x) * t,
            a.y + (b.y - a.y) * t,
            a.pressure + (b.pressure - a.pressure) * t,
          ),
        );
      }
      add(b);
    }
    parts.add(part);
    return parts.where((p) => p.length > 1).toList();
  }

  Rect _bounds() {
    var left = points.first.x, right = left;
    var top = points.first.y, bottom = top;
    for (final p in points) {
      left = math.min(left, p.x);
      right = math.max(right, p.x);
      top = math.min(top, p.y);
      bottom = math.max(bottom, p.y);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  static List<StrokeSegment> buildSegments(
    StrokeTool tool,
    double width,
    List<StrokePoint> points,
  ) {
    double widthAt(StrokePoint p) {
      if (tool != StrokeTool.pen) return width;
      // Quantised so neighbouring segments can share one path.
      const steps = 8;
      final pressure = (p.pressure * steps).round() / steps;
      return width * (0.4 + 1.2 * pressure);
    }

    if (points.isEmpty) return const [];
    if (points.length == 1) {
      final p = points.single;
      return [StrokeSegment(p.offset, p.offset, p.offset, widthAt(p))];
    }
    if (tool == StrokeTool.shape || tool == StrokeTool.tape) {
      return [
        for (var i = 1; i < points.length; i++)
          StrokeSegment(
            points[i - 1].offset,
            (points[i - 1].offset + points[i].offset) / 2,
            points[i].offset,
            width,
          ),
      ];
    }
    final result = <StrokeSegment>[];
    var from = points.first.offset;
    for (var i = 1; i < points.length - 1; i++) {
      final control = points[i].offset;
      final to = (control + points[i + 1].offset) / 2;
      result.add(StrokeSegment(from, control, to, widthAt(points[i])));
      from = to;
    }
    final last = points.last;
    result.add(StrokeSegment(from, from, last.offset, widthAt(last)));
    return result;
  }

  static double _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lengthSquared = ab.distanceSquared;
    if (lengthSquared == 0) return (p - a).distance;
    final ap = p - a;
    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lengthSquared).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  // Little-endian uint16 triples (x, y, pressure); coordinates at 1/32 unit.
  static const _coordinateScale = 32.0;
  static const _bytesPerPoint = 6;

  static Uint8List encodePoints(List<StrokePoint> points) {
    int pack(double v) => v.round().clamp(0, 0xFFFF);
    final data = ByteData(points.length * _bytesPerPoint);
    for (var i = 0; i < points.length; i++) {
      final at = i * _bytesPerPoint;
      final p = points[i];
      data
        ..setUint16(at, pack(p.x * _coordinateScale), Endian.little)
        ..setUint16(at + 2, pack(p.y * _coordinateScale), Endian.little)
        ..setUint16(at + 4, pack(p.pressure * 0xFFFF), Endian.little);
    }
    return data.buffer.asUint8List();
  }

  static List<StrokePoint> decodePoints(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length % _bytesPerPoint != 0) {
      throw const FormatException('Invalid stroke data');
    }
    final data = ByteData.sublistView(bytes);
    return [
      for (var at = 0; at < bytes.length; at += _bytesPerPoint)
        StrokePoint(
          data.getUint16(at, Endian.little) / _coordinateScale,
          data.getUint16(at + 2, Endian.little) / _coordinateScale,
          data.getUint16(at + 4, Endian.little) / 0xFFFF,
        ),
    ];
  }
}
