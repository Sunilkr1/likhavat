import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:likhavat/features/editor/application/markdown_controller.dart';

void main() {
  test('bold toggles on and off around the selection', () {
    final c = MarkdownController(text: 'hello world')
      ..selection = const TextSelection(baseOffset: 0, extentOffset: 5)
      ..toggleInline('**');
    expect(c.text, '**hello** world');
    c.toggleInline('**');
    expect(c.text, 'hello world');
  });

  test('line prefix applies to the cursor line only', () {
    final c = MarkdownController(text: 'one\ntwo')
      ..selection = const TextSelection.collapsed(offset: 5)
      ..toggleLinePrefix('# ');
    expect(c.text, 'one\n# two');
    expect(c.selection.baseOffset, 7);
    c.toggleLinePrefix('# ');
    expect(c.text, 'one\ntwo');
  });

  testWidgets('styling never changes the text length', (tester) async {
    const text = '# Title\n**bold** *it* ~~no~~ 2 * 3 * 4 **\n\nend';
    final c = MarkdownController(text: text);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(child: TextField(controller: c, maxLines: 9)),
      ),
    );
    final span = c.buildTextSpan(
      context: tester.element(find.byType(TextField)),
      withComposing: false,
    );
    expect(span.toPlainText(), text);
  });
}
