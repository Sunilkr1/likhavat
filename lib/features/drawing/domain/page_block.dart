import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../../core/fonts.dart';
import 'page_item.dart';

part 'page_sticker.dart';

/// Typed content placed on a handwriting page.
sealed class PageBlock extends PageItem {
  PageBlock({
    required this.id,
    required this.seq,
    required this.position,
    required this.width,
    required this.fontSize,
    required this.color,
  });

  factory PageBlock.fromMap(Map<String, Object?> map) {
    double number(String key) => (map[key]! as num).toDouble();
    final data = jsonDecode(map['data']! as String) as Map<String, dynamic>;
    final id = map['id']! as String;
    final seq = map['seq']! as int;
    final position = Offset(number('x'), number('y'));
    final color = map['color']! as int;
    return switch (map['type']) {
      'table' => PageTable(
        id: id,
        seq: seq,
        position: position,
        width: number('width'),
        fontSize: number('font_size'),
        color: color,
        rows: [
          for (final row in data['rows'] as List) (row as List).cast<String>(),
        ],
      ),
      'sticker' => PageSticker(
        id: id,
        seq: seq,
        position: position,
        fontSize: number('font_size'),
        color: color,
        text: data['text'] as String,
        isLabel: data['label'] as bool,
      ),
      _ => PageText(
        id: id,
        seq: seq,
        position: position,
        width: number('width'),
        fontSize: number('font_size'),
        color: color,
        text: data['text'] as String,
        link: data['link'] as String?,
      ),
    };
  }

  @override
  final String id;
  @override
  final int seq;
  final Offset position;

  /// Text wraps at this width.
  final double width;
  final double fontSize;

  /// ARGB
  final int color;

  String get _type;
  Map<String, Object?> get _data;

  void paint(Canvas canvas);

  @override
  PageBlock? recolored({required String id, required int color});

  Map<String, Object?> toMap({required String noteId, required int page}) => {
    'id': id,
    'note_id': noteId,
    'page': page,
    'seq': seq,
    'type': _type,
    'x': position.dx,
    'y': position.dy,
    'width': width,
    'font_size': fontSize,
    'color': color,
    'data': jsonEncode(_data),
  };

  @override
  bool isInside(Path lasso) => lasso.contains(bounds.center);

  @override
  bool isHit(Offset position, double radius) =>
      bounds.inflate(radius).contains(position);

  static TextPainter _layout(
    String text, {
    required double fontSize,
    required int color,
    required double maxWidth,
    bool underline = false,
    bool bold = false,
    double height = 1.4,
  }) => TextPainter(
    textDirection: TextDirection.ltr,
    textWidthBasis: TextWidthBasis.longestLine,
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: AppFonts.latin,
        fontFamilyFallback: AppFonts.fallback,
        fontSize: fontSize,
        height: height,
        color: Color(color),
        fontWeight: bold ? FontWeight.w700 : null,
        decoration: underline ? TextDecoration.underline : null,
        decorationColor: Color(color),
      ),
    ),
  )..layout(maxWidth: math.max(1, maxWidth));
}

class PageText extends PageBlock {
  PageText({
    required super.id,
    required super.seq,
    required super.position,
    required super.width,
    required super.fontSize,
    required super.color,
    required this.text,
    this.link,
  });

  final String text;

  /// Web address opened from the selection bar.
  final String? link;

  late final TextPainter _painter = PageBlock._layout(
    text,
    fontSize: fontSize,
    color: color,
    maxWidth: width,
    underline: link != null,
  );

  @override
  String get _type => 'text';
  @override
  Map<String, Object?> get _data => {'text': text, 'link': ?link};

  @override
  late final Rect bounds = position & _painter.size;

  @override
  void paint(Canvas canvas) => _painter.paint(canvas, position);

  @override
  PageText recolored({required String id, required int color}) =>
      _with(id: id, color: color);

  @override
  PageText copy({
    required String id,
    int? seq,
    double scale = 1,
    Offset origin = Offset.zero,
    Offset delta = Offset.zero,
  }) => _with(
    id: id,
    seq: seq,
    position: origin + (position - origin) * scale + delta,
    width: width * scale,
    fontSize: fontSize * scale,
  );

  PageText withText(String text, String? link) => PageText(
    id: id,
    seq: seq,
    position: position,
    width: width,
    fontSize: fontSize,
    color: color,
    text: text,
    link: link,
  );

  PageText _with({
    required String id,
    int? seq,
    Offset? position,
    double? width,
    double? fontSize,
    int? color,
  }) => PageText(
    id: id,
    seq: seq ?? this.seq,
    position: position ?? this.position,
    width: width ?? this.width,
    fontSize: fontSize ?? this.fontSize,
    color: color ?? this.color,
    text: text,
    link: link,
  );
}

/// Equal columns; the first row is the header.
class PageTable extends PageBlock {
  PageTable({
    required super.id,
    required super.seq,
    required super.position,
    required super.width,
    required super.fontSize,
    required super.color,
    required this.rows,
  });

  final List<List<String>> rows;

  int get columnCount => rows.first.length;
  double get _columnWidth => width / columnCount;
  double get _padding => fontSize * 0.45;

  late final List<List<TextPainter>> _cells = [
    for (final (index, row) in rows.indexed)
      [
        for (final cell in row)
          PageBlock._layout(
            cell,
            fontSize: fontSize,
            color: color,
            maxWidth: _columnWidth - _padding * 2,
            bold: index == 0,
          ),
      ],
  ];

  late final List<double> _heights = [
    for (final row in _cells)
      row.map((c) => c.height).reduce(math.max) + _padding * 2,
  ];

  @override
  String get _type => 'table';
  @override
  Map<String, Object?> get _data => {'rows': rows};

  @override
  late final Rect bounds =
      position & Size(width, _heights.reduce((a, b) => a + b));

  @override
  void paint(Canvas canvas) {
    final line = Paint()
      ..color = Color(color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = fontSize / 14;
    canvas
      ..drawRect(
        position & Size(width, _heights.first),
        Paint()..color = Color(color).withValues(alpha: 0.1),
      )
      ..drawRect(bounds, line);
    var y = position.dy;
    for (final (r, row) in _cells.indexed) {
      if (r > 0) {
        canvas.drawLine(Offset(bounds.left, y), Offset(bounds.right, y), line);
      }
      for (final (c, cell) in row.indexed) {
        cell.paint(
          canvas,
          Offset(position.dx + c * _columnWidth + _padding, y + _padding),
        );
      }
      y += _heights[r];
    }
    for (var c = 1; c < columnCount; c++) {
      final x = position.dx + c * _columnWidth;
      canvas.drawLine(Offset(x, bounds.top), Offset(x, bounds.bottom), line);
    }
  }

  @override
  PageTable recolored({required String id, required int color}) =>
      _with(id: id, color: color, rows: rows);

  PageTable withRows(List<List<String>> rows) =>
      _with(id: id, color: color, rows: rows);

  PageTable _with({
    required String id,
    required int color,
    required List<List<String>> rows,
  }) => PageTable(
    id: id,
    seq: seq,
    position: position,
    width: width,
    fontSize: fontSize,
    color: color,
    rows: rows,
  );

  @override
  PageTable copy({
    required String id,
    int? seq,
    double scale = 1,
    Offset origin = Offset.zero,
    Offset delta = Offset.zero,
  }) => PageTable(
    id: id,
    seq: seq ?? this.seq,
    position: origin + (position - origin) * scale + delta,
    width: width * scale,
    fontSize: fontSize * scale,
    color: color,
    rows: rows,
  );
}
