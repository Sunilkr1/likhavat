import 'package:material_ui/material_ui.dart';

import 'app_dialog.dart';

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      title: title,
      actions: [
        DialogAction.cancel(context),
        DialogAction(
          action,
          () => Navigator.pop(context, true),
          style: destructive ? ActionStyle.destructive : ActionStyle.primary,
        ),
      ],
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
  return result ?? false;
}

/// Returns the trimmed text, or null when cancelled or left empty.
Future<String?> textInputDialog(
  BuildContext context, {
  required String title,
  String initial = '',
  int maxLength = 60,
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (_) =>
        _TextInputDialog(title: title, initial: initial, maxLength: maxLength),
  );
  final trimmed = result?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.initial,
    required this.maxLength,
  });
  final int maxLength;
  final String title;
  final String initial;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDialog(
    title: widget.title,
    actions: [
      DialogAction.cancel(context),
      DialogAction(
        'Save',
        () => Navigator.pop(context, _controller.text),
        style: ActionStyle.primary,
      ),
    ],
    child: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: widget.maxLength,
      decoration: dialogField(context),
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: (value) => Navigator.pop(context, value),
    ),
  );
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
