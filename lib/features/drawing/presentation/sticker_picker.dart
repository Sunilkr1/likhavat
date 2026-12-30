import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_dialog.dart';
import '../domain/page_block.dart';

/// Ready-made stickers. Emoji come from the tablet's own font.
abstract final class Stickers {
  static const quick = ['⭐', '🔥', '❤️', '✅', '🎯', '💡', '📌', '🐼'];

  static const groups = {
    'Study': [
      '⭐', '✅', '❌', '❓', '❗', '💡', '📌', '📎', '📚', '📝', //
      '✏️', '📐', '🔬', '🧪', '🧮', '🌍', '💻', '⏰', '📅', '🎓',
      '🏆', '🎯', '💯', '🚩',
    ],
    'Animals': [
      '🐼', '🐱', '🐶', '🦊', '🐰', '🐯', '🦁', '🐸', '🐵', '🐨', //
      '🐧', '🦉', '🦄', '🦋', '🐝', '🐢', '🐬', '🐘',
    ],
    'Mood': [
      '😀', '😂', '😍', '😎', '🤔', '😴', '😭', '😡', '🥳', '😇', //
      '👍', '👏', '🙏', '💪', '❤️', '🔥', '✨', '🌈',
    ],
    'Festival': [
      '🪔', '🎆', '🎇', '🎉', '🎂', '🎁', '🎈', '🌙', '🎄', '🏏', //
      '⚽', '🎨', '🎵', '🌸', '🌻', '☀️', '🍕', '☕', '🚀', '✈️',
    ],
  };

  static const labels = <StickerChoice>[
    (text: 'Important', color: 0xFFD6452C),
    (text: 'Remember', color: 0xFF1D4ED8),
    (text: 'Exam', color: 0xFF7C3AED),
    (text: 'Done', color: 0xFF15803D),
  ];

  static const labelColors = [
    0xFFD6452C, 0xFFF59E0B, 0xFF15803D, 0xFF0D9488, 0xFF1D4ED8, //
    0xFF7C3AED, 0xFFDB2777, 0xFF1B1B1F,
  ];
}

/// All stickers, and a label with your own words.
Future<StickerChoice?> showStickerPicker(BuildContext context) =>
    showDialog(context: context, builder: (_) => const _StickerPicker());

class _StickerPicker extends StatefulWidget {
  const _StickerPicker();

  @override
  State<_StickerPicker> createState() => _StickerPickerState();
}

class _StickerPickerState extends State<_StickerPicker> {
  final _label = TextEditingController();
  int _color = Stickers.labelColors.first;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _useLabel() {
    final text = _label.text.trim();
    if (text.isNotEmpty) Navigator.pop(context, (text: text, color: _color));
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  @override
  Widget build(BuildContext context) => AppDialog(
    title: 'Stickers',
    width: 600,
    actions: [
      DialogAction.cancel(context),
      DialogAction('Use my label', _useLabel, style: ActionStyle.primary),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _label,
          maxLength: PageSticker.maxLabelLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: dialogField(context, label: 'Make your own label'),
          onSubmitted: (_) => _useLabel(),
        ),
        const SizedBox(height: 8),
        Wrap(
          children: [
            for (final (index, color) in Stickers.labelColors.indexed)
              ChoiceTile(
                label: 'Label colour ${index + 1}',
                selected: color == _color,
                onTap: () => setState(() => _color = color),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Color(color),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
          ],
        ),
        for (final MapEntry(key: name, value: emojis)
            in Stickers.groups.entries) ...[
          _heading(name),
          Wrap(
            children: [
              for (final emoji in emojis)
                ChoiceTile(
                  label: emoji,
                  selected: false,
                  onTap: () =>
                      Navigator.pop(context, (text: emoji, color: null)),
                  child: Text(emoji, style: const TextStyle(fontSize: 26)),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}
