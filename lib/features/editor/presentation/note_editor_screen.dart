import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawing/presentation/drawing_editor.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/domain/note.dart';
import '../application/open_notes.dart';
import 'checklist_editor.dart';
import 'note_tabs.dart';
import 'text_note_editor.dart';

/// Loads the full note and hands it to the editor for its type.
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({required this.noteId, this.isNew = false, super.key});

  final String noteId;

  /// New notes left empty are discarded on close.
  final bool isNew;

  static Future<void> open(
    BuildContext context,
    String noteId, {
    bool isNew = false,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NoteEditorScreen(noteId: noteId, isNew: isNew),
    ),
  );

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  late String _noteId = widget.noteId;
  late Future<Note?> _note = _load();
  late bool _isNew = widget.isNew;
  final _renameRequests = _Signal();

  Future<Note?> _load() => ref.read(notesRepositoryProvider).getById(_noteId);

  @override
  void initState() {
    super.initState();
    // Providers may not change while the tree is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(openNoteIdsProvider.notifier).open(_noteId);
    });
  }

  @override
  void dispose() {
    _renameRequests.dispose();
    super.dispose();
  }

  void _select(String id) {
    if (id == _noteId) {
      _renameRequests.fire();
      return;
    }
    setState(() {
      _noteId = id;
      _isNew = false;
      _note = _load();
    });
  }

  void _close(String id) {
    final open = ref.read(openNoteIdsProvider);
    ref.read(openNoteIdsProvider.notifier).close(id);
    if (id != _noteId) return;
    final shown = [...?ref.read(openNotesProvider).value?.map((n) => n.id)];
    final next = open.where((o) => o != id && shown.contains(o)).lastOrNull;
    next == null ? Navigator.of(context).pop() : _select(next);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      NoteTabs(currentId: _noteId, onSelect: _select, onClose: _close),
      Expanded(
        // The tabs already keep clear of the status bar.
        child: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          child: FutureBuilder(
            key: ValueKey(_noteId),
            future: _note,
            builder: (context, snapshot) => _editor(snapshot),
          ),
        ),
      ),
    ],
  );

  Widget _editor(AsyncSnapshot<Note?> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final note = snapshot.data;
    if (note == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This note could not be opened.')),
      );
    }
    return switch (note.type) {
      NoteType.text => TextNoteEditor(note: note, isNew: _isNew),
      NoteType.checklist => ChecklistEditor(note: note, isNew: _isNew),
      NoteType.drawing => DrawingEditor(
        note: note,
        isNew: _isNew,
        renameRequests: _renameRequests,
      ),
    };
  }
}

class _Signal extends ChangeNotifier {
  void fire() => notifyListeners();
}
