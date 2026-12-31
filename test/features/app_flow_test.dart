import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:likhavat/app/app.dart';
import 'package:likhavat/core/database/app_database.dart';
import 'package:likhavat/core/providers.dart';
import 'package:likhavat/features/drawing/application/drawing_controller.dart';
import 'package:likhavat/features/drawing/presentation/drawing_canvas.dart';
import 'package:likhavat/features/folders/presentation/app_sidebar.dart';
import 'package:likhavat/features/notes/presentation/note_card.dart';
import 'package:likhavat/features/splash/presentation/splash_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_database.dart';

void main() {
  /// Lets real database futures finish between frames.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<AppDatabase> launch(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final database = (await tester.runAsync(openTestDatabase))!;
    addTearDown(database.close);
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          sharedPreferencesProvider.overrideWithValue(preferences),
        ],
        child: const LikhavatApp(showSplash: false),
      ),
    );
    await settle(tester);
    return database;
  }

  Future<void> newNote(WidgetTester tester, String type) async {
    await tester.tap(find.byTooltip('New note'));
    await settle(tester);
    await tester.tap(find.text(type).last);
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await settle(tester);
  }

  for (final size in const [Size(1280, 905), Size(905, 1280), Size(640, 900)]) {
    testWidgets('text note is autosaved and listed at $size', (tester) async {
      await launch(tester, size);
      await newNote(tester, 'Text note');
      await tester.enterText(find.byType(TextField).first, 'My title');
      await tester.enterText(find.byType(TextField).last, 'Body text');
      await close(tester);
      expect(
        find.descendant(
          of: find.byType(NoteCard),
          matching: find.text('My title'),
        ),
        findsOneWidget,
      );
      expect(find.text('Body text'), findsOneWidget);
    });
  }

  testWidgets('an empty new note is discarded', (tester) async {
    await launch(tester, const Size(1280, 905));
    for (final type in ['Text note', 'Checklist', 'Handwriting']) {
      await newNote(tester, type);
      await close(tester);
    }
    expect(find.text('Start a new note'), findsOneWidget);
  });

  testWidgets('checklist rows can be added and removed', (tester) async {
    await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Checklist');
    await tester.enterText(find.byType(TextField).last, 'Milk');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Tea');
    await tester.tap(find.byType(Checkbox).first);
    await tester.tap(find.byTooltip('Remove item').last);
    await close(tester);
    expect(find.text('☑ Milk'), findsOneWidget);
  });

  testWidgets('pencil draws, then fingers only move the page', (tester) async {
    final database = await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Handwriting');
    final center = tester.getCenter(find.byType(DrawingCanvas));
    Future<void> drag(PointerDeviceKind kind) async {
      final gesture = await tester.startGesture(center, kind: kind);
      await gesture.moveBy(const Offset(40, 10));
      await gesture.moveBy(const Offset(40, 30));
      await gesture.up();
      await settle(tester);
    }

    await drag(PointerDeviceKind.touch);
    await drag(PointerDeviceKind.stylus);
    await drag(PointerDeviceKind.touch);
    await close(tester);
    final rows = await tester.runAsync(() => database.db.query('strokes'));
    expect(rows, hasLength(2));
  });

  testWidgets('pressing harder gives clearly wider ink', (tester) async {
    await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Handwriting');
    final canvas = find.byType(DrawingCanvas);
    Future<double> widthAt(double force, int pointer) async {
      final at = tester.getCenter(canvas) + Offset(0, (pointer - 42) * 20);
      PointerEvent move(double dx) => PointerMoveEvent(
        pointer: pointer,
        kind: PointerDeviceKind.stylus,
        position: at + Offset(dx, 0),
        pressure: force,
        pressureMin: 0,
      );
      tester.binding
        ..handlePointerEvent(
          PointerDownEvent(
            pointer: pointer,
            kind: PointerDeviceKind.stylus,
            position: at,
            pressure: force,
            pressureMin: 0,
          ),
        )
        ..handlePointerEvent(move(30))
        ..handlePointerEvent(move(60))
        ..handlePointerEvent(
          PointerUpEvent(
            pointer: pointer,
            kind: PointerDeviceKind.stylus,
            position: at + const Offset(60, 0),
          ),
        );
      await settle(tester);
      final strokes = tester.widget<DrawingCanvas>(canvas).controller.strokes;
      return strokes.last.segments.last.width;
    }

    // Measured with the tablet's own pencil: a light, normal and hard hand.
    final light = await widthAt(0.02, 41);
    final normal = await widthAt(0.083, 42);
    final hard = await widthAt(0.35, 43);
    expect(normal, greaterThan(light * 1.2));
    expect(hard, greaterThan(normal * 1.4));
  });

  testWidgets('a locked page stays still and does not close on back', (
    tester,
  ) async {
    await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Handwriting');
    Future<void> pinch() async {
      final center = tester.getCenter(find.byType(DrawingCanvas));
      final a = await tester.startGesture(center - const Offset(50, 0));
      final b = await tester.startGesture(center + const Offset(50, 0));
      await a.moveBy(const Offset(-80, 0));
      await b.moveBy(const Offset(80, 0));
      await a.up();
      await b.up();
      await settle(tester);
    }

    Matrix4 view() => tester
        .widget<Transform>(
          find
              .descendant(
                of: find.byType(DrawingCanvas),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform;

    final before = view();
    await tester.tap(find.byTooltip('Lock page'));
    await settle(tester);
    await pinch();
    expect(view(), before);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(DrawingCanvas), findsOneWidget);

    await tester.tap(find.byTooltip('Unlock page'));
    await settle(tester);
    await pinch();
    expect(view(), isNot(before));
  });

  testWidgets('a page can be added with its own type', (tester) async {
    await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Handwriting');
    await tester.tap(find.byTooltip('Add page'));
    await settle(tester);
    await tester.tap(find.text('Graph'));
    await settle(tester);
    expect(find.text('2 / 2'), findsOneWidget);
  });

  testWidgets('a folder gets a panda and its colour', (tester) async {
    await launch(tester, const Size(1280, 905));
    await tester.tap(find.byTooltip('New folder').first);
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Biology');
    await tester.tap(find.text('🐼').last);
    await settle(tester);
    await tester.tap(find.text('Save'));
    await settle(tester);
    // In the sidebar and among the notes.
    expect(find.text('Biology'), findsNWidgets(2));
    expect(find.text('🐼'), findsNWidgets(2));
  });

  testWidgets('settings open the privacy policy', (tester) async {
    await launch(tester, const Size(1280, 905));
    await tester.tap(find.text('Settings'));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Privacy policy'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Privacy policy'));
    await settle(tester);
    expect(find.text('Your notes stay on your device'), findsOneWidget);
  });

  testWidgets('ink, table and link live on one page; pages overview opens', (
    tester,
  ) async {
    await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Handwriting');
    final page = tester.getRect(find.byType(DrawingCanvas));
    await tester.dragFrom(
      page.topCenter + const Offset(-150, 220),
      const Offset(200, 20),
    );
    await settle(tester);

    await tester.tap(find.byTooltip('Insert'));
    await settle(tester);
    await tester.tap(find.text('Table'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'विषय');
    await tester.enterText(find.byType(TextField).at(1), 'Marks');
    await tester.tap(find.text('Done'));
    await settle(tester);

    await tester.tap(find.byTooltip('Insert'));
    await settle(tester);
    await tester.tap(find.text('Link'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'not a link');
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('Enter an address like example.com'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'example.com');
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.byTooltip('Open link'), findsOneWidget);

    await tester.tap(find.text('1 / 1'));
    await settle(tester);
    expect(find.text('All pages'), findsOneWidget);
    await tester.tap(find.text('1'));
    await settle(tester);
    expect(find.text('1 / 1'), findsOneWidget);
  });

  testWidgets('arrow, sticker and gold ink are one tap away', (tester) async {
    final database = await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Handwriting');
    final page = tester.getRect(find.byType(DrawingCanvas));
    await tester.tap(find.byTooltip('Shapes'));
    await settle(tester);
    for (final shape in ['Square', 'Rectangle', 'Circle', 'Oval', 'Arrow']) {
      await tester.tap(find.byTooltip(shape));
      await settle(tester);
    }
    await tester.tap(find.byTooltip('All colours'));
    await settle(tester);
    await tester.tap(find.text('Shine'));
    await settle(tester);
    await tester.tap(find.byTooltip('Gold'));
    await tester.tap(find.text('Use colour'));
    await settle(tester);
    await tester.dragFrom(
      page.topCenter + const Offset(-150, 250),
      const Offset(200, 60),
    );
    await settle(tester);
    await tester.tap(find.byTooltip('Stickers'));
    await settle(tester);
    await tester.tap(find.text('🐼'));
    await settle(tester);
    await tester.tapAt(page.center);
    await tester.tapAt(page.center + const Offset(90, 90));
    await close(tester);
    final (strokes, blocks) = (await tester.runAsync(
      () async => (
        await database.db.query('strokes'),
        await database.db.query('page_blocks'),
      ),
    ))!;
    expect(strokes.single['tool'], 'shape');
    expect(strokes.single['color'], 0xFFD4A017);
    expect(blocks.map((b) => b['type']), ['sticker', 'sticker']);
  });

  testWidgets('tabs switch between open notes', (tester) async {
    await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Text note');
    await tester.enterText(find.byType(TextField).first, 'First');
    await tester.enterText(find.byType(TextField).last, 'First body');
    await close(tester);
    await newNote(tester, 'Handwriting');
    // The tab of the open note renames it.
    await tester.tap(find.text('Handwriting'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Second');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('Second'), findsOneWidget);
    await tester.tap(find.text('First'));
    await settle(tester);
    expect(find.text('First body'), findsOneWidget);
    await tester.tap(find.byTooltip('Close tab').first);
    await settle(tester);
    expect(find.byType(DrawingCanvas), findsOneWidget);
    await close(tester);
    expect(find.text('First body'), findsOneWidget);
  });

  testWidgets('closing a menu leaves no ink and keeps the note open', (
    tester,
  ) async {
    await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Handwriting');
    final canvas = find.byType(DrawingCanvas);
    for (final menu in ['More', 'Insert']) {
      final entry = find.text(menu == 'More' ? 'Rename note' : 'Table');
      await tester.tap(find.byTooltip(menu));
      await settle(tester);
      expect(entry, findsOneWidget);
      await tester.tapAt(tester.getCenter(canvas));
      await settle(tester);
      expect(entry, findsNothing);
      expect(tester.widget<DrawingCanvas>(canvas).controller.items, isEmpty);
      await tester.tap(find.byTooltip(menu));
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(entry, findsNothing);
      expect(canvas, findsOneWidget);
    }
  });

  testWidgets('a camera cutout moves the sidebar, not the notes', (
    tester,
  ) async {
    const cutout = 50.0;
    await launch(tester, const Size(1280, 905));
    final sidebar = tester.getRect(find.byType(AppSidebar));
    final title = tester.getTopLeft(find.text('Start a new note'));
    tester.view.padding = const FakeViewPadding(left: cutout);
    await settle(tester);
    expect(
      tester.getRect(find.byType(AppSidebar)).width,
      sidebar.width + cutout,
    );
    expect(
      tester.getTopLeft(find.text('Start a new note')).dx,
      title.dx + cutout / 2,
    );
  });

  testWidgets('the pen stays visible when a page is deleted', (tester) async {
    await launch(tester, const Size(1280, 905));
    await newNote(tester, 'Handwriting');
    int pen() => tester
        .widget<DrawingCanvas>(find.byType(DrawingCanvas))
        .controller
        .colorOf(DrawingTool.pen)!;
    final onPaper = pen();
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await settle(tester);
    }

    await tap(find.byTooltip('Add page'));
    await tester.ensureVisible(find.text('Blackboard'));
    await tap(find.text('Blackboard'));
    expect(pen(), 0xFFFFFFFF);
    await tap(find.byTooltip('Previous page'));
    expect(pen(), onPaper);
    await tap(find.byTooltip('More'));
    await tap(find.text('Delete page'));
    await tap(find.text('Delete'));
    expect(find.text('1 / 1'), findsOneWidget);
    expect(pen(), 0xFFFFFFFF);
  });

  testWidgets('the splash ends by itself', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SplashGate(child: Text('app'))),
    );
    expect(find.text('Likhavat'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Likhavat'), findsNothing);
  });

  for (final size in const [Size(1200, 850), Size(850, 1200), Size(640, 900)]) {
    testWidgets('all tools fit at $size', (tester) async {
      await launch(tester, size);
      await newNote(tester, 'Handwriting');
      for (final tool in DrawingTool.values) {
        await tester.ensureVisible(find.byTooltip(tool.label));
        await tester.tap(find.byTooltip(tool.label));
        await settle(tester);
      }
    });
  }
}
