import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dialogs.dart';
import '../../browser/presentation/browser_split.dart';
import '../../export/presentation/export_sheet.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/domain/note.dart';
import '../application/autosave.dart';
import '../application/markdown_controller.dart';
import 'title_field.dart';

class TextNoteEditor extends ConsumerStatefulWidget {
  const TextNoteEditor({required this.note, required this.isNew, super.key});
  final Note note;
  final bool isNew;

  @override
  ConsumerState<TextNoteEditor> createState() => _TextNoteEditorState();
}

class _TextNoteEditorState extends ConsumerState<TextNoteEditor>
    with AutosaveMixin {
  late final _repository = ref.read(notesRepositoryProvider);
  late final _title = TextEditingController(text: widget.note.title);
  late final _body = MarkdownController(text: widget.note.content);
  final _undo = UndoHistoryController();
  final _bodyFocus = FocusNode();
  late String _lastBody = widget.note.content;
  bool _browserOpen = false;

  @override
  void initState() {
    super.initState();
    _repository; // Resolve while `ref` is usable; needed again in dispose.
    _body.addListener(() {
      // Also fires for cursor moves, which are not edits.
      if (_body.text == _lastBody) return;
      _lastBody = _body.text;
      scheduleSave();
    });
  }

  @override
  Future<void> persist() => _repository.updateContent(
    widget.note.id,
    title: _title.text.trim(),
    content: _body.text,
    plainText: _body.text,
  );

  @override
  void dispose() {
    final empty = _title.text.trim().isEmpty && _body.text.trim().isEmpty;
    final saved = closeAutosave();
    if (widget.isNew && empty) {
      saved.then((_) => _repository.deleteForever(widget.note.id));
    }
    _title.dispose();
    _body.dispose();
    _undo.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  /// Puts [text] on its own line at the cursor, or at the end.
  void _insert(String text) {
    final value = _body.value;
    final at = value.selection.isValid
        ? value.selection.end
        : value.text.length;
    final before = value.text.substring(0, at);
    final gap = before.isEmpty || before.endsWith('\n') ? '' : '\n';
    final added = '$gap$text\n';
    _body.value = TextEditingValue(
      text: '$before$added${value.text.substring(at)}',
      selection: TextSelection.collapsed(offset: at + added.length),
    );
    showMessage(context, 'Added to the note');
  }

  void _format(VoidCallback action) {
    action();
    _bodyFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        ValueListenableBuilder(
          valueListenable: _undo,
          builder: (_, value, _) => Row(
            children: [
              IconButton(
                tooltip: 'Undo',
                onPressed: value.canUndo ? _undo.undo : null,
                icon: const Icon(Icons.undo),
              ),
              IconButton(
                tooltip: 'Redo',
                onPressed: value.canRedo ? _undo.redo : null,
                icon: const Icon(Icons.redo),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Search the web',
          isSelected: _browserOpen,
          icon: const Icon(Icons.public),
          onPressed: () => setState(() => _browserOpen = !_browserOpen),
        ),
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
      child: BrowserSplit(
        open: _browserOpen,
        onClose: () => setState(() => _browserOpen = false),
        onAddText: _insert,
        onAddLink: (title, address) => _insert('$title\n$address'),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: TitleField(
                    controller: _title,
                    onChanged: scheduleSave,
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _body,
                    focusNode: _bodyFocus,
                    undoController: _undo,
                    autofocus: widget.isNew,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 17, height: 1.5),
                    decoration: const InputDecoration(
                      hintText: 'Start writing…',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.fromLTRB(24, 8, 24, 24),
                    ),
                  ),
                ),
                _FormatBar(
                  onBold: () => _format(() => _body.toggleInline('**')),
                  onItalic: () => _format(() => _body.toggleInline('*')),
                  onStrike: () => _format(() => _body.toggleInline('~~')),
                  onHeading: () => _format(() => _body.toggleLinePrefix('# ')),
                  onBullet: () => _format(() => _body.toggleLinePrefix('• ')),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _FormatBar extends StatelessWidget {
  const _FormatBar({
    required this.onBold,
    required this.onItalic,
    required this.onStrike,
    required this.onHeading,
    required this.onBullet,
  });

  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onStrike;
  final VoidCallback onHeading;
  final VoidCallback onBullet;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(8),
    child: Wrap(
      spacing: 4,
      children: [
        for (final (tooltip, icon, action) in [
          ('Bold', Icons.format_bold, onBold),
          ('Italic', Icons.format_italic, onItalic),
          ('Strikethrough', Icons.format_strikethrough, onStrike),
          ('Heading', Icons.title, onHeading),
          ('Bullet', Icons.format_list_bulleted, onBullet),
        ])
          IconButton(tooltip: tooltip, icon: Icon(icon), onPressed: action),
      ],
    ),
  );
}
