import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/fonts.dart';
import '../domain/note.dart';
import 'create_note.dart';

enum _Start {
  handwrite('Handwrite'),
  type('Type'),
  checklist('Checklist'),
  pdf('PDF');

  const _Start(this.label);
  final String label;
}

/// Shown while there are no notes: one drawn card for each way to begin.
class StartCards extends ConsumerWidget {
  const StartCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void start(_Start start) => switch (start) {
      _Start.handwrite => createNote(context, ref, NoteType.drawing),
      _Start.type => createNote(context, ref, NoteType.text),
      _Start.checklist => createNote(context, ref, NoteType.checklist),
      _Start.pdf => createFromPdf(context, ref),
    };
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 88),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Start a new note',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontFamily: AppFonts.heading,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 22,
            runSpacing: 22,
            children: [
              for (final card in _Start.values)
                SizedBox(
                  width: 164,
                  height: 184,
                  child: Material(
                    color: theme.colorScheme.surfaceContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => start(card),
                      child: Column(
                        children: [
                          Expanded(
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: _StartArt(card),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              card.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small pictures on the cards, drawn for a width of 164.
class _StartArt extends CustomPainter {
  const _StartArt(this.card);
  final _Start card;

  static const _ink = Color(0xFF2B2B30);
  static const _blue = Color(0xFF3B8BF0);
  static const _red = Color(0xFFE5484D);
  static const _green = Color(0xFF2EA66B);
  static const _grey = Color(0xFFD4D6DB);

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static void _box(
    Canvas canvas,
    Rect rect,
    double radius,
    Color color, {
    bool shadow = false,
  }) {
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    if (shadow) {
      canvas.drawRRect(
        shape.shift(const Offset(0, 2)),
        Paint()
          ..color = const Color(0x26000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    canvas.drawRRect(shape, Paint()..color = color);
  }

  /// A word's worth of handwriting.
  static void _scribble(
    Canvas canvas,
    Offset from,
    double length, [
    Color color = _ink,
  ]) {
    final path = Path()..moveTo(from.dx, from.dy);
    for (var x = 0.0; x < length; x += 6) {
      path
        ..relativeQuadraticBezierTo(1.5, -5, 3, -1)
        ..relativeQuadraticBezierTo(1, 4, 3, 1);
    }
    canvas.drawPath(path, _stroke(color, 1.8));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF1F2F5))
      ..scale(size.width / 164);
    switch (card) {
      case _Start.handwrite:
        _box(
          canvas,
          const Rect.fromLTWH(18, 18, 128, 140),
          10,
          Colors.white,
          shadow: true,
        );
        _scribble(canvas, const Offset(32, 42), 54);
        canvas.drawLine(
          const Offset(31, 50),
          const Offset(92, 47),
          _stroke(_blue, 2.5),
        );
        _box(
          canvas,
          const Rect.fromLTWH(58, 62, 44, 13),
          3,
          const Color(0xFFFFE07A),
        );
        _scribble(canvas, const Offset(32, 71), 90);
        _scribble(canvas, const Offset(32, 92), 48);
        canvas.drawOval(const Rect.fromLTWH(90, 80, 38, 19), _stroke(_red, 2));
        _scribble(canvas, const Offset(98, 92), 20);
        // The pencil.
        final body = Path()
          ..addPolygon(const [
            Offset(92, 112),
            Offset(104, 108),
            Offset(170, 134),
            Offset(166, 146),
            Offset(99, 119),
          ], true);
        canvas
          ..drawLine(
            const Offset(32, 112),
            const Offset(92, 112),
            _stroke(_blue, 2.5),
          )
          ..drawPath(body, Paint()..color = const Color(0xFFFFFFFF))
          ..drawPath(body, _stroke(const Color(0xFFAEB4BF), 1.5))
          ..drawCircle(const Offset(93, 112.5), 2, Paint()..color = _blue);
      case _Start.type:
        _box(
          canvas,
          const Rect.fromLTWH(18, 18, 128, 140),
          10,
          Colors.white,
          shadow: true,
        );
        final letter = _stroke(_ink, 3.5);
        canvas
          ..drawLine(const Offset(33, 34), const Offset(53, 34), letter)
          ..drawLine(const Offset(43, 34), const Offset(43, 56), letter)
          ..drawLine(
            const Offset(61, 31),
            const Offset(61, 58),
            _stroke(_blue, 2),
          );
        for (final (x, y, width) in const [
          (70.0, 34.0, 62.0),
          (70.0, 48.0, 44.0),
          (32.0, 70.0, 100.0),
          (32.0, 82.0, 78.0),
        ]) {
          _box(canvas, Rect.fromLTWH(x, y, width, 5), 3, _grey);
        }
        _box(
          canvas,
          const Rect.fromLTWH(28, 98, 150, 26),
          13,
          Colors.white,
          shadow: true,
        );
        for (final (index, color) in const [
          _ink,
          _blue,
          _red,
          _green,
        ].indexed) {
          _box(canvas, Rect.fromLTWH(42 + index * 27, 106, 13, 10), 3, color);
        }
      case _Start.checklist:
        _box(
          canvas,
          const Rect.fromLTWH(18, 18, 128, 140),
          10,
          Colors.white,
          shadow: true,
        );
        for (final (index, color) in const [
          _green,
          _blue,
          Color(0xFFF2A93B),
          null,
        ].indexed) {
          final y = 32.0 + index * 24;
          if (color == null) {
            canvas.drawRRect(
              RRect.fromLTRBR(33, y, 47, y + 14, const Radius.circular(4)),
              _stroke(_grey, 2),
            );
          } else {
            _box(canvas, Rect.fromLTWH(32, y - 1, 16, 16), 5, color);
            canvas.drawPath(
              Path()
                ..moveTo(36, y + 7)
                ..lineTo(39, y + 10)
                ..lineTo(44, y + 4),
              _stroke(Colors.white, 2),
            );
          }
          _box(
            canvas,
            Rect.fromLTWH(58, y + 4, index.isEven ? 72 : 54, 6),
            3,
            _grey,
          );
        }
      case _Start.pdf:
        canvas
          ..save()
          ..translate(94, 24)
          ..rotate(0.12);
        _box(
          canvas,
          const Rect.fromLTWH(0, 0, 54, 74),
          7,
          const Color(0xFFDDEBFE),
          shadow: true,
        );
        canvas.restore();
        _box(
          canvas,
          const Rect.fromLTWH(34, 24, 72, 94),
          8,
          Colors.white,
          shadow: true,
        );
        for (final (y, width) in const [(38.0, 46.0), (48.0, 52.0)]) {
          _box(canvas, Rect.fromLTWH(44, y, width, 5), 3, _grey);
        }
        _box(
          canvas,
          const Rect.fromLTWH(44, 59, 40, 11),
          3,
          const Color(0xFFFFE07A),
        );
        _scribble(canvas, const Offset(46, 86), 42, _blue);
        _box(canvas, const Rect.fromLTWH(24, 94, 46, 22), 6, _red);
        TextPainter(
            text: const TextSpan(
              text: 'PDF',
              style: TextStyle(
                fontFamily: AppFonts.latin,
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            textDirection: TextDirection.ltr,
          )
          ..layout()
          ..paint(canvas, const Offset(33, 97));
    }
  }

  @override
  bool shouldRepaint(_StartArt oldDelegate) => oldDelegate.card != card;
}
