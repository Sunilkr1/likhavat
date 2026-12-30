import 'dart:ui';

import 'stroke.dart';

enum PaperStyle {
  plain('Plain'),
  ruled('Ruled'),
  narrowRuled('Narrow ruled'),
  grid('Grid'),
  graph('Graph'),
  dotted('Dotted'),
  legal('Yellow legal'),
  cornell('Cornell notes'),
  todo('To-do list'),
  planner('Weekly planner'),
  music('Music sheet'),
  dark('Blackboard');

  const PaperStyle(this.label);
  final String label;
}

class PaperLine {
  const PaperLine(this.from, this.to, this.color, [this.width = 1]);
  final Offset from;
  final Offset to;
  final int color;
  final double width;
}

/// Page background as plain geometry, so the screen, PNG and PDF renderers all
/// draw exactly the same paper.
class PaperArt {
  const PaperArt._(this.background, this.lines, this.dots);

  factory PaperArt.of(PaperStyle style) => _cache[style] ??= _build(style);

  final int background;
  final List<PaperLine> lines;
  final List<Offset> dots;

  static const dotColor = 0xFF9FB0C8;
  static const dotRadius = 1.8;

  static const _white = 0xFFFFFFFF;
  static const _blue = 0xFFC9D7EE;
  static const _red = 0xFFF2A0A0;
  static const _strong = 0xFF9DB4DA;
  static final _cache = <PaperStyle, PaperArt>{};

  static PaperArt _build(PaperStyle style) {
    final width = DrawingPage.size.width;
    final height = DrawingPage.size.height;
    final lines = <PaperLine>[];
    final dots = <Offset>[];

    void across(
      double y, {
      double from = 0,
      double? to,
      int color = _blue,
      double w = 1,
    }) =>
        lines.add(PaperLine(Offset(from, y), Offset(to ?? width, y), color, w));
    void down(
      double x, {
      double from = 0,
      double? to,
      int color = _blue,
      double w = 1,
    }) => lines.add(
      PaperLine(Offset(x, from), Offset(x, to ?? height), color, w),
    );
    void ruled(
      double gap, {
      double top = 100,
      double? bottom,
      double left = 0,
    }) {
      for (var y = top; y < (bottom ?? height); y += gap) {
        across(y, from: left);
      }
    }

    void grid(double gap, {int color = _blue, int strongEvery = 0}) {
      int shade(int i) =>
          strongEvery > 0 && i % strongEvery == 0 ? _strong : color;
      for (var i = 1; i * gap < height; i++) {
        across(i * gap, color: shade(i));
      }
      for (var i = 1; i * gap < width; i++) {
        down(i * gap, color: shade(i));
      }
    }

    void box(Rect r, {int color = _strong, double w = 1.5}) {
      across(r.top, from: r.left, to: r.right, color: color, w: w);
      across(r.bottom, from: r.left, to: r.right, color: color, w: w);
      down(r.left, from: r.top, to: r.bottom, color: color, w: w);
      down(r.right, from: r.top, to: r.bottom, color: color, w: w);
    }

    var background = _white;
    switch (style) {
      case PaperStyle.plain:
        break;
      case PaperStyle.ruled:
        ruled(40);
        down(90, color: _red, w: 1.5);
      case PaperStyle.narrowRuled:
        ruled(28, top: 84);
      case PaperStyle.grid:
        grid(40);
      case PaperStyle.graph:
        grid(20, strongEvery: 5);
      case PaperStyle.dotted:
        for (var y = 40.0; y < height; y += 40) {
          for (var x = 40.0; x < width; x += 40) {
            dots.add(Offset(x, y));
          }
        }
      case PaperStyle.legal:
        background = 0xFFFFF6BF;
        ruled(40);
        down(110, color: _red, w: 1.5);
        down(116, color: _red, w: 1.5);
      case PaperStyle.cornell:
        ruled(40, top: 160, bottom: 1160, left: 290);
        across(120, color: _strong, w: 2);
        across(1180, color: _strong, w: 2);
        down(290, from: 120, to: 1180, color: _strong, w: 2);
      case PaperStyle.todo:
        across(110, from: 60, to: width - 60, color: _strong, w: 2);
        for (var y = 180.0; y < height - 40; y += 60) {
          box(Rect.fromLTWH(60, y - 32, 26, 26));
          across(y, from: 106, to: width - 60);
        }
      case PaperStyle.planner:
        const margin = 40.0;
        final w = (width - margin * 3) / 2;
        final h = (height - margin * 5) / 4;
        for (var i = 0; i < 8; i++) {
          final r = Rect.fromLTWH(
            margin + (i % 2) * (w + margin),
            margin + (i ~/ 2) * (h + margin),
            w,
            h,
          );
          box(r);
          across(r.top + 44, from: r.left, to: r.right, color: _strong);
          for (var y = r.top + 88; y < r.bottom - 10; y += 40) {
            across(y, from: r.left + 14, to: r.right - 14);
          }
        }
      case PaperStyle.music:
        for (var top = 100.0; top + 56 < height - 40; top += 130) {
          for (var i = 0; i < 5; i++) {
            across(top + i * 14, from: 50, to: width - 50, color: 0xFF8A94A6);
          }
        }
      case PaperStyle.dark:
        background = 0xFF1E2A2F;
        grid(40, color: 0xFF2C3B41);
    }
    return PaperArt._(background, lines, dots);
  }
}
