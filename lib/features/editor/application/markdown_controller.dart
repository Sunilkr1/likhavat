import 'package:material_ui/material_ui.dart';

final _inline = RegExp(
  r'(\*\*)(?=\S)(.+?)(\*\*)|(~~)(?=\S)(.+?)(~~)|(\*)(?=[^\s*])([^*\n]+?)(\*)',
);
final _heading = RegExp(r'^(#{1,3}) ');

/// Styles light Markdown. [marker] is the look of the `**` and `#` symbols;
/// when null they are left out, as in exports.
TextSpan markdownSpan(String text, TextStyle base, {TextStyle? marker}) {
  List<TextSpan> inline(String line) {
    final spans = <TextSpan>[];
    var end = 0;
    for (final match in _inline.allMatches(line)) {
      spans.add(TextSpan(text: line.substring(end, match.start)));
      final (group, style) = match[1] != null
          ? (1, const TextStyle(fontWeight: FontWeight.w700))
          : match[4] != null
          ? (4, const TextStyle(decoration: TextDecoration.lineThrough))
          : (7, const TextStyle(fontStyle: FontStyle.italic));
      spans.addAll([
        if (marker != null) TextSpan(text: match[group], style: marker),
        TextSpan(text: match[group + 1], style: style),
        if (marker != null) TextSpan(text: match[group + 2], style: marker),
      ]);
      end = match.end;
    }
    return spans..add(TextSpan(text: line.substring(end)));
  }

  TextSpan styledLine(String line) {
    final heading = _heading.firstMatch(line);
    if (heading == null) return TextSpan(children: inline(line));
    final size = (base.fontSize ?? 17) * (1.7 - heading[1]!.length * 0.2);
    return TextSpan(
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w700),
      children: [
        if (marker != null) TextSpan(text: heading[0], style: marker),
        ...inline(line.substring(heading.end)),
      ],
    );
  }

  final lines = text.split('\n');
  return TextSpan(
    style: base,
    children: [
      for (final (index, line) in lines.indexed) ...[
        styledLine(line),
        if (index < lines.length - 1) const TextSpan(text: '\n'),
      ],
    ],
  );
}

/// Text controller that styles light Markdown in place. The text itself is
/// never altered, so cursor positions, search and sharing keep working.
class MarkdownController extends TextEditingController {
  MarkdownController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) => markdownSpan(
    text,
    style ?? const TextStyle(),
    marker: TextStyle(color: Theme.of(context).colorScheme.outline),
  );

  /// Wraps the selection in [mark], or unwraps it if already wrapped.
  void toggleInline(String mark) {
    final range = _validSelection();
    final before = range.textBefore(text);
    final inside = range.textInside(text);
    final after = range.textAfter(text);
    if (before.endsWith(mark) && after.startsWith(mark)) {
      value = TextEditingValue(
        text:
            before.substring(0, before.length - mark.length) +
            inside +
            after.substring(mark.length),
        selection: TextSelection(
          baseOffset: range.start - mark.length,
          extentOffset: range.end - mark.length,
        ),
      );
      return;
    }
    value = TextEditingValue(
      text: '$before$mark$inside$mark$after',
      selection: TextSelection(
        baseOffset: range.start + mark.length,
        extentOffset: range.end + mark.length,
      ),
    );
  }

  /// Adds or removes [prefix] at the start of the cursor's line.
  void toggleLinePrefix(String prefix) {
    final cursor = _validSelection().end;
    final start = text.lastIndexOf('\n', cursor - 1 < 0 ? 0 : cursor - 1);
    final lineStart = cursor == 0 ? 0 : start + 1;
    final has = text.startsWith(prefix, lineStart);
    final updated = has
        ? text.replaceRange(lineStart, lineStart + prefix.length, '')
        : text.replaceRange(lineStart, lineStart, prefix);
    final moved = has ? cursor - prefix.length : cursor + prefix.length;
    value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(
        offset: moved.clamp(lineStart, updated.length),
      ),
    );
  }

  TextSelection _validSelection() => selection.isValid
      ? TextSelection(baseOffset: selection.start, extentOffset: selection.end)
      : TextSelection.collapsed(offset: text.length);
}
