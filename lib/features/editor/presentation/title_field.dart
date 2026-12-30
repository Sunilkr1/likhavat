import 'package:material_ui/material_ui.dart';

class TitleField extends StatelessWidget {
  const TitleField({
    required this.controller,
    required this.onChanged,
    this.style,
    super.key,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: (_) => onChanged(),
    style: style ?? Theme.of(context).textTheme.headlineSmall,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.next,
    decoration: const InputDecoration(
      hintText: 'Title',
      border: InputBorder.none,
    ),
  );
}
