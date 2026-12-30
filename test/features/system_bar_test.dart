import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:likhavat/app/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (brightness, icons) in [
    (Brightness.light, Brightness.dark),
    (Brightness.dark, Brightness.light),
  ]) {
    testWidgets('clock is readable on a see-through $brightness header', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(brightness),
          home: Scaffold(appBar: AppBar(backgroundColor: Colors.transparent)),
        ),
      );
      final style = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            ),
          )
          .value;
      expect(style.statusBarIconBrightness, icons);
    });
  }
}
