import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/app_dialog.dart';
import '../domain/folder.dart';
import 'folder_badge.dart';

/// Name, colour and picture of a folder. Null when cancelled or unnamed.
Future<({String name, FolderLook look})?> showFolderDialog(
  BuildContext context, {
  Folder? folder,
}) => showDialog(
  context: context,
  builder: (_) => _FolderDialog(folder: folder),
);

class _FolderDialog extends StatefulWidget {
  const _FolderDialog({this.folder});
  final Folder? folder;

  @override
  State<_FolderDialog> createState() => _FolderDialogState();
}

class _FolderDialogState extends State<_FolderDialog> {
  static const _icons = [
    '🐼', '🐱', '🐶', '🦊', '🐰', '🐯', '🦁', '🐸', '🦄', '🦋', //
    '📚', '✏️', '🎓', '📐', '🧮', '🔬', '🧪', '💻', '🌍', '🎨',
    '🎵', '⚽', '🏏', '💼', '💰', '🏠', '✈️', '🍕', '🌸', '🌙',
    '⭐', '🔥', '❤️', '🎯', '💡', '🚀',
  ];

  late final _name = TextEditingController(text: widget.folder?.name);
  late var _look = widget.folder?.look ?? const FolderLook(icon: '🐼');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    Navigator.pop(context, name.isEmpty ? null : (name: name, look: _look));
  }

  Widget _choice({
    required String label,
    required bool selected,
    required FolderLook look,
    required Widget child,
  }) => ChoiceTile(
    label: label,
    selected: selected,
    onTap: () => setState(() => _look = look),
    child: child,
  );

  @override
  Widget build(BuildContext context) => AppDialog(
    title: widget.folder == null ? 'New folder' : 'Edit folder',
    width: 540,
    actions: [
      DialogAction.cancel(context),
      DialogAction('Save', _save, style: ActionStyle.primary),
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        FolderBadge(look: _look, size: 96),
        TextField(
          controller: _name,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          decoration: dialogField(context, label: 'Name'),
          onSubmitted: (_) => _save(),
        ),
        Wrap(
          children: [
            for (var i = 1; i < NotePalette.colors.length; i++)
              _choice(
                label: NotePalette.colors[i].$1,
                selected: _look.color == i,
                look: FolderLook(color: i, icon: _look.icon),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: NotePalette.colors[i].$2,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
          ],
        ),
        Wrap(
          children: [
            _choice(
              label: 'No picture',
              selected: _look.icon == null,
              look: FolderLook(color: _look.color),
              child: const Icon(Icons.block),
            ),
            for (final icon in _icons)
              _choice(
                label: icon,
                selected: _look.icon == icon,
                look: FolderLook(color: _look.color, icon: icon),
                child: Text(icon, style: const TextStyle(fontSize: 22)),
              ),
          ],
        ),
      ],
    ),
  );
}
