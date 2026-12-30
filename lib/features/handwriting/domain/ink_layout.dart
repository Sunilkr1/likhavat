import 'dart:ui';

import '../../drawing/domain/stroke.dart';

/// Pen strokes that can be writing, unlike highlighter marks and shapes.
bool isWriting(Stroke stroke) =>
    stroke.tool == StrokeTool.pen ||
    stroke.tool == StrokeTool.ballpoint ||
    stroke.tool == StrokeTool.neon ||
    stroke.tool == StrokeTool.pencil;

Rect inkBounds(Iterable<Stroke> strokes) =>
    strokes.map((s) => s.bounds).reduce((a, b) => a.expandToInclude(b));

double median(Iterable<double> values) {
  final sorted = values.toList()..sort();
  return sorted[sorted.length ~/ 2];
}

/// Groups strokes into written lines, top to bottom, each left to right.
List<List<Stroke>> splitIntoLines(Iterable<Stroke> strokes) {
  final writing = strokes.where(isWriting).toList();
  if (writing.isEmpty) return const [];
  // Typical letter height: dots, dashes and matras would pull a median down.
  final heights = writing.map((s) => s.bounds.height).toList()..sort();
  final letter = heights[(heights.length * 0.75).floor()].clamp(16.0, 200.0);

  // Letters first, so small marks join the line they are closest to.
  bool isSmall(Stroke s) => s.bounds.height < letter * 0.4;
  final lines = <List<Stroke>>[];
  double middle(List<Stroke> line) =>
      median(line.map((s) => s.bounds.center.dy));

  // Left to right, each letter compared with the end of the line: slanted
  // lines drift in height, but neighbours stay close.
  final letters = writing.where((s) => !isSmall(s)).toList()
    ..sort((a, b) => a.bounds.left.compareTo(b.bounds.left));
  for (final stroke in letters) {
    List<Stroke>? best;
    var bestGap = letter * 0.8;
    for (final line in lines) {
      final tail = line.skip(line.length > 3 ? line.length - 3 : 0).toList();
      final gap = (middle(tail) - stroke.bounds.center.dy).abs();
      if (gap < bestGap) {
        best = line;
        bestGap = gap;
      }
    }
    best == null ? lines.add([stroke]) : best.add(stroke);
  }
  for (final stroke in writing.where(isSmall)) {
    double gap(List<Stroke> line) {
      final near = line
          .map((s) => s.bounds)
          .where(
            (b) => (b.center.dx - stroke.bounds.center.dx).abs() < letter * 2,
          );
      if (near.isEmpty) return double.infinity;
      return near
          .map((b) => (b.center.dy - stroke.bounds.center.dy).abs())
          .reduce((a, b) => a < b ? a : b);
    }

    final sorted = [...lines]..sort((a, b) => gap(a).compareTo(gap(b)));
    if (sorted.isNotEmpty && gap(sorted.first) < letter * 1.3) {
      sorted.first.add(stroke);
    } else {
      lines.add([stroke]);
    }
  }
  for (final line in lines) {
    line.sort((a, b) => a.bounds.left.compareTo(b.bounds.left));
  }
  return lines..sort((a, b) => middle(a).compareTo(middle(b)));
}

/// Splits one line into words at gaps clearly wider than those inside words.
List<List<Stroke>> splitIntoWords(List<Stroke> line) {
  final sorted = [...line]
    ..sort((a, b) => a.bounds.left.compareTo(b.bounds.left));
  final gap = inkBounds(sorted).height * 0.35;
  final words = <List<Stroke>>[];
  var right = double.negativeInfinity;
  for (final stroke in sorted) {
    if (words.isEmpty || stroke.bounds.left - right > gap) {
      words.add([stroke]);
    } else {
      words.last.add(stroke);
    }
    if (stroke.bounds.right > right) right = stroke.bounds.right;
  }
  return words;
}
