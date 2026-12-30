import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_dialog.dart';

/// Lets the user mix any ink colour. Returns ARGB, or null when cancelled.
Future<int?> showColorDialog(BuildContext context, int initial) =>
    showDialog<int>(
      context: context,
      builder: (_) => _ColorDialog(initial: Color(initial)),
    );

class _ColorDialog extends StatefulWidget {
  const _ColorDialog({required this.initial});
  final Color initial;

  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late HSVColor _color = HSVColor.fromColor(widget.initial);

  Widget _slider(
    String label,
    double value,
    double max,
    ValueChanged<double> onChanged,
  ) => Row(
    children: [
      SizedBox(width: 84, child: Text(label)),
      Expanded(
        child: Slider(
          value: value,
          max: max,
          onChanged: (value) => setState(() => onChanged(value)),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => AppDialog(
    title: 'Mix a colour',
    actions: [
      DialogAction.cancel(context),
      DialogAction(
        'Use colour',
        () => Navigator.pop(context, _color.toColor().toARGB32()),
        style: ActionStyle.primary,
      ),
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 64,
          decoration: BoxDecoration(
            color: _color.toColor(),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        const SizedBox(height: 12),
        _slider('Hue', _color.hue, 360, (v) => _color = _color.withHue(v)),
        _slider(
          'Strength',
          _color.saturation,
          1,
          (v) => _color = _color.withSaturation(v),
        ),
        _slider(
          'Brightness',
          _color.value,
          1,
          (v) => _color = _color.withValue(v),
        ),
      ],
    ),
  );
}
