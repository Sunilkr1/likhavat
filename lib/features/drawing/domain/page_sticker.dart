part of 'page_block.dart';

/// What the sticker tool puts down: an emoji, or a label when [color] is set.
typedef StickerChoice = ({String text, int? color});

/// An emoji on a white disc, or words on a coloured label.
class PageSticker extends PageBlock {
  PageSticker({
    required super.id,
    required super.seq,
    required super.position,
    required super.fontSize,
    required super.color,
    required this.text,
    required this.isLabel,
  }) : super(width: 0);

  /// A new sticker with its middle at [center].
  factory PageSticker.at(Offset center, StickerChoice choice) {
    PageSticker build(Offset position) => PageSticker(
      id: '',
      seq: 0,
      position: position,
      fontSize: choice.color == null ? 52 : 26,
      color: choice.color ?? 0xFFFFFFFF,
      text: choice.text,
      isLabel: choice.color != null,
    );
    return build(center - build(Offset.zero).bounds.size.center(Offset.zero));
  }

  static const maxLabelLength = 24;

  final String text;
  final bool isLabel;

  late final TextPainter _painter = PageBlock._layout(
    text,
    fontSize: fontSize,
    color: isLabel ? _readableOn(color) : 0xFF000000,
    maxWidth: double.infinity,
    bold: isLabel,
    height: 1.2,
  );

  static int _readableOn(int background) =>
      Color(background).computeLuminance() > 0.45 ? 0xFF1B1B1F : 0xFFFFFFFF;

  @override
  String get _type => 'sticker';
  @override
  Map<String, Object?> get _data => {'text': text, 'label': isLabel};

  @override
  late final Rect bounds =
      position &
      (isLabel
          ? Size(
              _painter.width + fontSize * 1.4,
              _painter.height + fontSize * 0.7,
            )
          : Size.square(fontSize * 1.65));

  @override
  void paint(Canvas canvas) {
    final shape = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          bounds,
          Radius.circular(isLabel ? fontSize * 0.5 : bounds.width / 2),
        ),
      );
    canvas
      ..drawPath(
        shape,
        Paint()
          ..color = const Color(0x33000000)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, fontSize * 0.05),
      )
      ..drawPath(shape, Paint()..color = Color(color));
    _painter.paint(canvas, bounds.center - _painter.size.center(Offset.zero));
  }

  @override
  PageSticker? recolored({required String id, required int color}) =>
      isLabel ? _with(id: id, color: color) : null; // An emoji has its own colours.

  PageSticker withText(String text) => _with(id: id, text: text);

  @override
  PageSticker copy({
    required String id,
    int? seq,
    double scale = 1,
    Offset origin = Offset.zero,
    Offset delta = Offset.zero,
  }) => _with(
    id: id,
    seq: seq,
    position: origin + (position - origin) * scale + delta,
    fontSize: fontSize * scale,
  );

  PageSticker _with({
    required String id,
    int? seq,
    Offset? position,
    double? fontSize,
    int? color,
    String? text,
  }) => PageSticker(
    id: id,
    seq: seq ?? this.seq,
    position: position ?? this.position,
    fontSize: fontSize ?? this.fontSize,
    color: color ?? this.color,
    text: text ?? this.text,
    isLabel: isLabel,
  );
}
