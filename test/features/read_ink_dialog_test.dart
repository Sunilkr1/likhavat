import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/features/drawing/domain/stroke.dart';
import 'package:likhavat/features/handwriting/data/ink_reader.dart';
import 'package:likhavat/features/handwriting/presentation/read_ink_dialog.dart';
import 'package:material_ui/material_ui.dart';

class _Reader extends InkReader {
  const _Reader();

  @override
  Future<bool> isReady(InkLanguage language) async => true;

  @override
  Future<List<List<String>>> readLines(
    Iterable<Stroke> strokes,
    InkLanguage language,
  ) async => [
    ['H', 'HI', 'Hl'],
  ];
}

void main() {
  testWidgets('another reading can be picked', (tester) async {
    ({String text, bool replace})? result;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [inkReaderProvider.overrideWithValue(const _Reader())],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await showReadInkDialog(context, const []),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Convert'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'HI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to page'));
    await tester.pumpAndSettle();
    expect(result, (text: 'HI', replace: false));
  });
}
