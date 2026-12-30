import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_dialog.dart';
import '../../browser/domain/web_address.dart';

/// Typed text, or a link when [withLink] is set. Null when cancelled.
Future<({String text, String? link})?> showTextBlockDialog(
  BuildContext context, {
  String text = '',
  String? link,
  bool withLink = false,
}) => showDialog(
  context: context,
  builder: (_) => _TextBlockDialog(text: text, link: link, withLink: withLink),
);

class _TextBlockDialog extends StatefulWidget {
  const _TextBlockDialog({
    required this.text,
    required this.link,
    required this.withLink,
  });
  final String text;
  final String? link;
  final bool withLink;

  @override
  State<_TextBlockDialog> createState() => _TextBlockDialogState();
}

class _TextBlockDialogState extends State<_TextBlockDialog> {
  late final _text = TextEditingController(text: widget.text);
  late final _link = TextEditingController(text: widget.link);
  String? _linkError;

  @override
  void dispose() {
    _text.dispose();
    _link.dispose();
    super.dispose();
  }

  void _save() {
    Uri? link;
    if (widget.withLink) {
      link = parseWebLink(_link.text);
      if (link == null) {
        setState(() => _linkError = 'Enter an address like example.com');
        return;
      }
    }
    final typed = _text.text.trim();
    final text = typed.isEmpty && link != null ? _link.text.trim() : typed;
    if (text.isEmpty) {
      Navigator.pop(context);
      return;
    }
    Navigator.pop(context, (text: text, link: link?.toString()));
  }

  @override
  Widget build(BuildContext context) => AppDialog(
    title: widget.withLink ? 'Link' : 'Text',
    width: 520,
    actions: [
      DialogAction.cancel(context),
      DialogAction('Done', _save, style: ActionStyle.primary),
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        if (widget.withLink)
          TextField(
            controller: _link,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: dialogField(
              context,
              label: 'Web address',
              error: _linkError,
            ),
          ),
        TextField(
          controller: _text,
          autofocus: !widget.withLink,
          minLines: widget.withLink ? 1 : 3,
          maxLines: widget.withLink ? 2 : 10,
          textCapitalization: TextCapitalization.sentences,
          decoration: dialogField(
            context,
            label: widget.withLink ? 'Name (optional)' : 'Text',
          ),
        ),
      ],
    ),
  );
}

/// Edits a table cell by cell. Null when cancelled.
Future<List<List<String>>?> showTableDialog(
  BuildContext context, {
  List<List<String>>? rows,
}) => showDialog(
  context: context,
  builder: (_) => _TableDialog(rows: rows ?? List.filled(3, ['', '', ''])),
);

class _TableDialog extends StatefulWidget {
  const _TableDialog({required this.rows});
  final List<List<String>> rows;

  @override
  State<_TableDialog> createState() => _TableDialogState();
}

class _TableDialogState extends State<_TableDialog> {
  static const _maxRows = 20;
  static const _maxColumns = 6;

  late final List<List<TextEditingController>> _cells = [
    for (final row in widget.rows)
      [for (final cell in row) TextEditingController(text: cell)],
  ];

  /// Removed cells are kept until the dialog closes: their fields may still
  /// be on screen for the current frame.
  final _removed = <TextEditingController>[];

  int get _columns => _cells.first.length;

  @override
  void dispose() {
    for (final cell in [..._cells.expand((row) => row), ..._removed]) {
      cell.dispose();
    }
    super.dispose();
  }

  void _addRow() => setState(
    () => _cells.add([
      for (var i = 0; i < _columns; i++) TextEditingController(),
    ]),
  );

  void _addColumn() => setState(() {
    for (final row in _cells) {
      row.add(TextEditingController());
    }
  });

  void _removeRow() => setState(() => _removed.addAll(_cells.removeLast()));

  void _removeColumn() => setState(() {
    for (final row in _cells) {
      _removed.add(row.removeLast());
    }
  });

  @override
  Widget build(BuildContext context) => AppDialog(
    title: 'Table',
    width: 800,
    scrollable: false,
    actions: [
      DialogAction.cancel(context),
      DialogAction(
        'Done',
        () => Navigator.pop(context, [
          for (final row in _cells) [for (final cell in row) cell.text.trim()],
        ]),
        style: ActionStyle.primary,
      ),
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              children: [
                for (final (r, row) in _cells.indexed)
                  Row(
                    children: [
                      for (final cell in row)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: TextField(
                              controller: cell,
                              minLines: 1,
                              maxLines: 3,
                              style: r == 0
                                  ? const TextStyle(fontWeight: FontWeight.w700)
                                  : null,
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: r == 0 ? 'Heading' : null,
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final (label, enabled, action) in [
              ('Add row', _cells.length < _maxRows, _addRow),
              ('Remove row', _cells.length > 1, _removeRow),
              ('Add column', _columns < _maxColumns, _addColumn),
              ('Remove column', _columns > 1, _removeColumn),
            ])
              OutlinedButton(
                onPressed: enabled ? action : null,
                child: Text(label),
              ),
          ],
        ),
      ],
    ),
  );
}
