import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/app/theme.dart';
import 'package:likhavat/features/drawing/presentation/color_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<int?> pickTyped(WidgetTester tester) async {
    int? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showColorDialog(
              context,
              0xFF1D4ED8,
              inks: const {'Red': 0xFFE11D48},
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '12AB');
    await tester.enterText(find.byType(TextField), '12ab34');
    await tester.tap(find.text('Use colour'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('a typed colour code is used', (tester) async {
    expect(await pickTyped(tester), 0xFF12AB34);
  });

  testWidgets('shimmering inks are offered only where they work', (
    tester,
  ) async {
    await pickTyped(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Shine'), findsNothing);
    final hex = find.byType(TextField);
    await tester.tapAt(
      tester.getBottomLeft(find.text('Grid')) + const Offset(0, 60),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(hex).controller!.text, isNot('1D4ED8'));
  });
}
