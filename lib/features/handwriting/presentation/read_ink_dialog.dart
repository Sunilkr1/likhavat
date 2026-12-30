import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/dialogs.dart';
import '../../drawing/domain/stroke.dart';
import '../data/ink_reader.dart';

/// Turns [strokes] into typed text. Returns the text to put on the page and
/// whether it replaces the writing, or null when closed.
Future<({String text, bool replace})?> showReadInkDialog(
  BuildContext context,
  List<Stroke> strokes,
) => showDialog(
  context: context,
  builder: (_) => _ReadInkDialog(strokes: strokes),
);

class _ReadInkDialog extends ConsumerStatefulWidget {
  const _ReadInkDialog({required this.strokes});
  final List<Stroke> strokes;

  @override
  ConsumerState<_ReadInkDialog> createState() => _ReadInkDialogState();
}

class _ReadInkDialogState extends ConsumerState<_ReadInkDialog> {
  final _text = TextEditingController();

  /// Remembered while the app runs.
  static InkLanguage _lastLanguage = InkLanguage.hindi;

  InkLanguage _language = _lastLanguage;

  /// Other readings, offered when a single line was read.
  List<String> _alternatives = const [];
  String? _status;
  bool _busy = false;
  bool _done = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final reader = ref.read(inkReaderProvider);
    final language = _lastLanguage = _language;
    void status(String? value, {required bool busy}) {
      if (mounted) {
        setState(() {
          _status = value;
          _busy = busy;
        });
      }
    }

    try {
      status('Reading…', busy: true);
      if (!await reader.isReady(language)) {
        status('Downloading ${language.label}, only once…', busy: true);
        await reader.download(language);
        status('Reading…', busy: true);
      }
      final lines = await reader.readLines(widget.strokes, language);
      final text = lines.map((line) => line.first).join('\n');
      if (!mounted) return;
      _text.text = text;
      _alternatives = lines.length == 1
          ? lines.single.take(6).toList()
          : const [];
      _done = text.isNotEmpty;
      status(text.isEmpty ? 'No writing was recognised.' : null, busy: false);
    } on FormatException catch (error) {
      status(error.message, busy: false);
    } on Exception catch (error) {
      debugPrint('Reading ink failed: $error');
      status('This could not be read. Please try again.', busy: false);
    }
  }

  void _finish({required bool replace}) {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    Navigator.pop(context, (text: text, replace: replace));
  }

  @override
  Widget build(BuildContext context) => AppDialog(
    title: 'Handwriting to text',
    width: 540,
    actions: [
      DialogAction.cancel(context, label: 'Close'),
      DialogAction(
        _done ? 'Read again' : 'Convert',
        _busy ? null : _read,
        style: _done ? ActionStyle.plain : ActionStyle.primary,
      ),
      if (_done) ...[
        DialogAction('Copy', () {
          Clipboard.setData(ClipboardData(text: _text.text));
          showMessage(context, 'Text copied');
        }),
        DialogAction(
          'Add to page',
          _busy ? null : () => _finish(replace: false),
        ),
        DialogAction(
          'Replace writing',
          _busy ? null : () => _finish(replace: true),
          style: ActionStyle.primary,
        ),
      ],
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<InkLanguage>(
          segments: [
            for (final language in InkLanguage.values)
              ButtonSegment(value: language, label: Text(language.label)),
          ],
          selected: {_language},
          onSelectionChanged: _busy
              ? null
              : (value) => setState(() => _language = value.single),
        ),
        const SizedBox(height: 16),
        if (_done) ...[
          TextField(
            controller: _text,
            minLines: 1,
            maxLines: 6,
            decoration: dialogField(context),
          ),
          if (_alternatives.length > 1) ...[
            const SizedBox(height: 12),
            const Text('Not right? Pick another reading:'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final reading in _alternatives)
                  ActionChip(
                    label: Text(reading),
                    onPressed: () => _text.text = reading,
                  ),
              ],
            ),
          ],
        ] else
          const Text(
            'Your writing is read on this tablet. The first use of a '
            'language downloads a small file.',
          ),
        if (_status case final String status) ...[
          const SizedBox(height: 12),
          Text(status),
        ],
        if (_busy) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
      ],
    ),
  );
}
