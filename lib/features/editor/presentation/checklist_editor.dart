import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../export/presentation/export_sheet.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/domain/note.dart';
import '../application/autosave.dart';
import '../domain/checklist.dart';
import 'title_field.dart';

class ChecklistEditor extends ConsumerStatefulWidget {
  const ChecklistEditor({required this.note, required this.isNew, super.key});
  final Note note;
  final bool isNew;

  @override
  ConsumerState<ChecklistEditor> createState() => _ChecklistEditorState();
}

class _Row {
  _Row(ChecklistItem item)
    : controller = TextEditingController(text: item.text),
      done = item.done;

  final key = UniqueKey();
  final focus = FocusNode();
  final TextEditingController controller;
  bool done;

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

class _ChecklistEditorState extends ConsumerState<ChecklistEditor>
    with AutosaveMixin {
  late final _repository = ref.read(notesRepositoryProvider);
  late final _title = TextEditingController(text: widget.note.title);
  late final List<_Row> _rows = [
    for (final item in Checklist.decode(widget.note.content)) _Row(item),
  ];

  @override
  void initState() {
    super.initState();
    _repository; // Resolve while `ref` is usable; needed again in dispose.
    if (_rows.isEmpty) _rows.add(_Row(const ChecklistItem(text: '')));
  }

  /// Blank rows are an editing aid and are not stored.
  List<ChecklistItem> get _items => [
    for (final row in _rows)
      if (row.controller.text.trim().isNotEmpty)
        ChecklistItem(text: row.controller.text.trim(), done: row.done),
  ];

  @override
  Future<void> persist() {
    final items = _items;
    return _repository.updateContent(
      widget.note.id,
      title: _title.text.trim(),
      content: Checklist.encode(items),
      plainText: Checklist.toPlainText(items),
    );
  }

  @override
  void dispose() {
    final empty = _title.text.trim().isEmpty && _items.isEmpty;
    final saved = closeAutosave();
    if (widget.isNew && empty) {
      saved.then((_) => _repository.deleteForever(widget.note.id));
    }
    _title.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addAfter(int index) {
    final row = _Row(const ChecklistItem(text: ''));
    setState(() => _rows.insert(index + 1, row));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) row.focus.requestFocus();
    });
  }

  void _remove(_Row row) {
    setState(() => _rows.remove(row));
    // The row's TextField still uses these until this frame is built.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
    scheduleSave();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        IconButton(
          tooltip: 'Download or share',
          icon: const Icon(Icons.download),
          onPressed: () async {
            await flush();
            if (!context.mounted) return;
            await showExportSheet(context, widget.note.id);
          },
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
            buildDefaultDragHandles: false,
            header: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TitleField(controller: _title, onChanged: scheduleSave),
            ),
            footer: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _addAfter(_rows.length - 1),
                icon: const Icon(Icons.add),
                label: const Text('Add item'),
              ),
            ),
            itemCount: _rows.length,
            onReorderItem: (from, to) {
              setState(() => _rows.insert(to, _rows.removeAt(from)));
              scheduleSave();
            },
            itemBuilder: (context, index) => _buildRow(context, index),
          ),
        ),
      ),
    ),
  );

  Widget _buildRow(BuildContext context, int index) {
    final row = _rows[index];
    return Row(
      key: row.key,
      children: [
        ReorderableDragStartListener(
          index: index,
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Icon(Icons.drag_indicator, size: 20),
          ),
        ),
        Checkbox(
          value: row.done,
          onChanged: (value) {
            setState(() => row.done = value ?? false);
            scheduleSave();
          },
        ),
        Expanded(
          child: TextField(
            controller: row.controller,
            focusNode: row.focus,
            onChanged: (_) => scheduleSave(),
            onSubmitted: (_) => _addAfter(index),
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onEditingComplete: () {}, // Focus is moved by _addAfter.
            style: TextStyle(
              fontSize: 17,
              color: row.done ? Theme.of(context).disabledColor : null,
              decoration: row.done ? TextDecoration.lineThrough : null,
            ),
            decoration: const InputDecoration(
              hintText: 'List item',
              border: InputBorder.none,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Remove item',
          onPressed: () => _remove(row),
          icon: const Icon(Icons.close, size: 20),
        ),
      ],
    );
  }
}
