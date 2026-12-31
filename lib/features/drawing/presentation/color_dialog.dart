import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_dialog.dart';
import '../domain/premium_ink.dart';
import 'ink_dot.dart';

/// Lets the user pick any ink colour. Returns ARGB, or null when cancelled.
Future<int?> showColorDialog(
  BuildContext context,
  int initial, {
  required Map<String, int> inks,
  bool shimmering = false,
}) => showDialog<int>(
  context: context,
  builder: (_) =>
      _ColorDialog(initial: initial, inks: inks, shimmering: shimmering),
);

enum _Tab { grid, spectrum, shine }

class _ColorDialog extends StatefulWidget {
  const _ColorDialog({
    required this.initial,
    required this.inks,
    required this.shimmering,
  });

  final int initial;
  final Map<String, int> inks;

  /// Whether the inks that shimmer can be used.
  final bool shimmering;

  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late int _color = widget.initial;
  var _tab = _Tab.grid;
  late final _hex = TextEditingController(text: _hexOf(_color));

  static String _hexOf(int color) =>
      (color & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _pick(int color) => setState(() {
    _color = color;
    _hex.text = _hexOf(color);
  });

  void _typed(String text) {
    final value = text.length == 6 ? int.tryParse(text, radix: 16) : null;
    if (value != null) setState(() => _color = 0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) => AppDialog(
    title: 'Colour',
    width: 440,
    actions: [
      DialogAction.cancel(context),
      DialogAction(
        'Use colour',
        () => Navigator.pop(context, _color),
        style: ActionStyle.primary,
      ),
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton(
          showSelectedIcon: false,
          segments: [
            const ButtonSegment(value: _Tab.grid, label: Text('Grid')),
            const ButtonSegment(value: _Tab.spectrum, label: Text('Spectrum')),
            if (widget.shimmering)
              const ButtonSegment(value: _Tab.shine, label: Text('Shine')),
          ],
          selected: {_tab},
          onSelectionChanged: (tabs) => setState(() => _tab = tabs.single),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 230,
          child: switch (_tab) {
            _Tab.grid => _Field(
              colorAt: _gridColor,
              painter: _GridPainter(_color),
              onPick: _pick,
            ),
            _Tab.spectrum => _Field(
              colorAt: _spectrumColor,
              painter: const _SpectrumPainter(),
              onPick: _pick,
            ),
            _Tab.shine => _shine(),
          },
        ),
        const SizedBox(height: 14),
        Row(
          spacing: 12,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: Color(_color),
                gradient: switch (PremiumInk.of(_color)) {
                  final ink? => LinearGradient(colors: ink.colors),
                  null => null,
                },
                borderRadius: BorderRadius.circular(12),
              ),
              child: const SizedBox(width: 72, height: 48),
            ),
            Expanded(
              child: TextField(
                controller: _hex,
                onChanged: _typed,
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
                ],
                decoration: dialogField(context, label: 'HEX'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (final MapEntry(key: name, value: color) in widget.inks.entries)
              _dot(name, color),
          ],
        ),
      ],
    ),
  );

  Widget _dot(String name, int color) => InkDot(
    name: name,
    color: color,
    selected: color == _color,
    onTap: () => _pick(color),
  );

  Widget _shine() => GridView.count(
    crossAxisCount: 4,
    childAspectRatio: 0.92,
    physics: const NeverScrollableScrollPhysics(),
    children: [
      for (final ink in PremiumInk.values)
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.scale(scale: 1.5, child: _dot(ink.label, ink.base)),
            const SizedBox(height: 6),
            Text(ink.label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
    ],
  );
}

const _columns = 13;
const _rows = 10;

/// First column greys, then the hues from dark at the top to pale below.
int _gridColor(double x, double y) {
  final column = (x * _columns).floor().clamp(0, _columns - 1);
  final row = (y * _rows).floor().clamp(0, _rows - 1);
  if (column == 0) {
    return HSLColor.fromAHSL(1, 0, 0, row / (_rows - 1)).toColor().toARGB32();
  }
  return HSLColor.fromAHSL(
    1,
    (column - 1) * 360 / (_columns - 1),
    0.92,
    0.14 + row * 0.088,
  ).toColor().toARGB32();
}

int _spectrumColor(double x, double y) =>
    HSLColor.fromAHSL(1, x * 359.9, 1, 1 - y).toColor().toARGB32();

/// Area of colours that is picked from by tapping or dragging.
class _Field extends StatelessWidget {
  const _Field({
    required this.colorAt,
    required this.painter,
    required this.onPick,
  });

  /// Colour at a place given in parts of the width and height.
  final int Function(double x, double y) colorAt;
  final CustomPainter painter;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) {
      void pick(Offset at) => onPick(
        colorAt(
          (at.dx / constraints.maxWidth).clamp(0, 1),
          (at.dy / constraints.maxHeight).clamp(0, 1),
        ),
      );
      return GestureDetector(
        onTapDown: (details) => pick(details.localPosition),
        onPanUpdate: (details) => pick(details.localPosition),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: CustomPaint(painter: painter, size: Size.infinite),
        ),
      );
    },
  );
}

class _GridPainter extends CustomPainter {
  const _GridPainter(this.selected);
  final int selected;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = Size(size.width / _columns, size.height / _rows);
    Rect? chosen;
    for (var row = 0; row < _rows; row++) {
      for (var column = 0; column < _columns; column++) {
        final color = _gridColor(
          (column + 0.5) / _columns,
          (row + 0.5) / _rows,
        );
        final rect = Offset(column * cell.width, row * cell.height) & cell;
        canvas.drawRect(rect.inflate(0.4), Paint()..color = Color(color));
        if (color == selected) chosen = rect;
      }
    }
    if (chosen == null) return;
    for (final (color, inset) in const [
      (Colors.black, 1.0),
      (Colors.white, 2.5),
    ]) {
      canvas.drawRect(
        chosen.deflate(inset),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      oldDelegate.selected != selected;
}

class _SpectrumPainter extends CustomPainter {
  const _SpectrumPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas
      ..drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            colors: [
              for (var hue = 0; hue <= 360; hue += 60)
                HSVColor.fromAHSV(1, hue % 360, 1, 1).toColor(),
            ],
          ).createShader(rect),
      )
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white,
              Color(0x00FFFFFF),
              Color(0x00000000),
              Colors.black,
            ],
            stops: [0, 0.5, 0.5, 1],
          ).createShader(rect),
      );
  }

  @override
  bool shouldRepaint(_SpectrumPainter oldDelegate) => false;
}
