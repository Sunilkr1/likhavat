import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:likhavat/features/browser/presentation/browser_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Needs the internet: opens a real page and selects text on it.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('selected text and the page link reach the note', (tester) async {
    final texts = <String>[];
    final links = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BrowserPanel(
            onClose: () {},
            onAddText: texts.add,
            onAddLink: (_, address) => links.add(address),
          ),
        ),
      ),
    );
    Future<void> waitFor(bool Function() done) async {
      for (var i = 0; i < 100 && !done(); i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(done(), isTrue);
    }

    await tester.enterText(find.byType(TextField), 'example.com');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump(const Duration(seconds: 1));
    await waitFor(
      () => find.byType(LinearProgressIndicator).evaluate().isEmpty,
    );
    await tester.pump(const Duration(seconds: 2));
    // The heading and text of example.com are in the upper part of the page.
    final page = tester.getRect(find.byType(WebViewWidget));
    for (var y = 0.08; y < 0.5; y += 0.05) {
      if (find.text('Add to note').evaluate().isNotEmpty) break;
      final finger = await tester.startGesture(
        Offset(page.center.dx * 0.7, page.top + page.height * y),
      );
      await tester.pump(const Duration(milliseconds: 1200));
      await finger.up();
      await tester.pump(const Duration(seconds: 1));
    }
    await waitFor(() => find.text('Add to note').evaluate().isNotEmpty);
    await tester.tap(find.text('Add to note'));
    expect(texts.single, isNotEmpty);
    debugPrint('SELECTED: ${texts.single}');
    await tester.tap(find.byTooltip('Add this page as a link'));
    await waitFor(() => links.isNotEmpty);
    expect(links.single.host, 'example.com');
  });
}
