import 'dart:math' as math;

import '../../drawing/domain/stroke.dart';
import 'ink_layout.dart';

/// Cleans up handwriting while keeping its own letter shapes: shaky curves are
/// smoothed, slanted lines levelled and jumping words brought into line.
abstract final class SmartScript {
  /// About 25 degrees. Steeper ink is a drawing, not a slanted line.
  static const _maxSlope = 0.47;

  /// Taller strokes are treated as drawings.
  static const _maxLetterHeight = 170.0;

  /// Returns replacement points by stroke id. Every written line that holds a
  /// stroke from [recentIds] is straightened as a whole; only the recent
  /// strokes are smoothed, so ink never wears away through repeated passes.
  static Map<String, List<StrokePoint>> tidy(
    Iterable<Stroke> strokes,
    Set<String> recentIds,
  ) {
    final writing = strokes.where(
      (s) => isWriting(s) && s.bounds.height <= _maxLetterHeight,
    );
    final result = <String, List<StrokePoint>>{};
    for (final line in splitIntoLines(writing)) {
      if (!line.any((s) => recentIds.contains(s.id))) continue;
      final shift = _levelling(line);
      for (final stroke in line) {
        final points = recentIds.contains(stroke.id)
            ? smooth(stroke.points)
            : stroke.points;
        final dy = shift[stroke.id] ?? (_) => 0.0;
        final moved = [
          for (final p in points)
            StrokePoint(
              p.x,
              (p.y + dy(p.x)).clamp(0.0, DrawingPage.size.height),
              p.pressure,
            ),
        ];
        final changed = Iterable<int>.generate(moved.length).any(
          (i) =>
              moved.length != stroke.points.length ||
              (moved[i].offset - stroke.points[i].offset).distance > 0.5,
        );
        if (changed) result[stroke.id] = moved;
      }
    }
    return result;
  }

  /// Vertical correction for each stroke, as a function of x.
  static Map<String, double Function(double)> _levelling(List<Stroke> line) {
    final bounds = inkBounds(line);
    final words = splitIntoWords(line);
    final height = median(words.map((w) => inkBounds(w).height));
    // Too short to tell slant from letter shapes.
    if (bounds.width < height * 2.5) return const {};

    final slope = _slope(line);
    final level = slope.abs() <= _maxSlope ? slope : 0.0;
    final centre = bounds.center.dx;
    double middleOf(List<Stroke> word) => median([
      for (final s in word)
        for (final p in s.points) p.y - level * (p.x - centre),
    ]);
    final target = median(words.map(middleOf));
    // "gym" and "add" sit differently on the same line. Only correct what is
    // clearly more than that.
    final tolerance = height * 0.18;
    return {
      for (final word in words)
        for (final stroke in word)
          stroke.id: (x) {
            final off = target - middleOf(word);
            final jump = off.sign * math.max(0, off.abs() - tolerance);
            return jump - level * (x - centre);
          },
    };
  }

  /// Least-squares slope through the letter centres.
  static double _slope(List<Stroke> line) {
    final centres = [for (final s in line) s.bounds.center];
    final mx = centres.map((c) => c.dx).reduce((a, b) => a + b) / line.length;
    final my = centres.map((c) => c.dy).reduce((a, b) => a + b) / line.length;
    var xy = 0.0, xx = 0.0;
    for (final c in centres) {
      xy += (c.dx - mx) * (c.dy - my);
      xx += (c.dx - mx) * (c.dx - mx);
    }
    return xx < 1 ? 0 : xy / xx;
  }

  /// Removes tremor. Sharp turns are kept, so letters stay readable.
  static List<StrokePoint> smooth(List<StrokePoint> points) {
    var result = points;
    for (var pass = 0; pass < 2; pass++) {
      if (result.length < 4) return result;
      final from = result;
      result = [
        from.first,
        for (var i = 1; i < from.length - 1; i++) _soften(from, i),
        from.last,
      ];
    }
    return result;
  }

  static StrokePoint _soften(List<StrokePoint> points, int i) {
    final a = points[i - 1], p = points[i], b = points[i + 1];
    final before = p.offset - a.offset, after = b.offset - p.offset;
    final dot = before.dx * after.dx + before.dy * after.dy;
    final isCorner = dot < before.distance * after.distance * 0.3;
    if (isCorner) return p;
    double mix(double x, double y, double z) => x * 0.25 + y * 0.5 + z * 0.25;
    return StrokePoint(
      mix(a.x, p.x, b.x),
      mix(a.y, p.y, b.y),
      mix(a.pressure, p.pressure, b.pressure),
    );
  }

  /// Strokes that [mark] crosses out: a level line through the middle of a
  /// word, or a scribble over it. Empty when it is ordinary writing.
  static List<Stroke> crossedOut(Stroke mark, Iterable<Stroke> others) {
    if (!isWriting(mark) || mark.points.length < 2) return const [];
    final m = mark.bounds;
    if (m.width < 30) return const [];
    var length = 0.0;
    for (var i = 1; i < mark.points.length; i++) {
      length += (mark.points[i].offset - mark.points[i - 1].offset).distance;
    }
    final isLine = length < m.width * 1.25 && m.height < m.width * 0.25;
    final isScribble = length > m.width * 3.5 && _turns(mark) >= 5;
    if (!isLine && !isScribble) return const [];

    final reached = others.where((s) {
      final b = s.bounds;
      return isWriting(s) &&
          b.center.dx > m.left &&
          b.center.dx < m.right &&
          b.top < m.bottom &&
          b.bottom > m.top;
    }).toList();
    if (reached.isEmpty) return const [];
    final word = inkBounds(reached);
    // It has to cover the word: this rules out crossing a "t" or an "H" next
    // to other letters.
    final covers =
        m.left <= word.left + word.width * 0.15 &&
        m.right >= word.right - word.width * 0.15;
    if (!covers) return const [];
    if (isLine) {
      // The Hindi headline runs along the top of a word and an underline
      // below it. Only the lower middle means "delete".
      final height = (m.center.dy - word.top) / math.max(word.height, 1);
      if (height < 0.42 || height > 0.8) return const [];
      if (word.width < word.height * 1.1) return const []; // H, A, +
    } else if (m.height < word.height * 0.3) {
      return const [];
    }
    // Dots and matras above or below go with their word.
    final area = word.inflate(4);
    final reach = word.height * 0.5;
    return others.where((s) {
      if (reached.contains(s)) return true;
      final b = s.bounds;
      return isWriting(s) &&
          b.height < word.height * 0.5 &&
          b.left >= area.left &&
          b.right <= area.right &&
          b.bottom > area.top - reach &&
          b.top < area.bottom + reach * 0.5;
    }).toList();
  }

  /// How often the pen changes between moving left and right.
  static int _turns(Stroke stroke) {
    var turns = 0;
    var direction = 0;
    var from = stroke.points.first.x;
    for (final p in stroke.points) {
      final step = p.x - from;
      if (step.abs() < 8) continue;
      final now = step.sign.toInt();
      if (direction != 0 && now != direction) turns++;
      direction = now;
      from = p.x;
    }
    return turns;
  }
}
