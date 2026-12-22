import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/src/presentation/canvas/quran_page_physics.dart';

/// A pager as the Mushaf's, 400 wide, that starts on page 10.
Future<PageController> _pump(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(400, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = PageController(initialPage: 10);
  addTearDown(controller.dispose);
  final turn = QuranPageTurn();
  await tester.pumpWidget(MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: NotificationListener<ScrollNotification>(
        onNotification: turn.onNotification,
        child: PageView.builder(
          controller: controller,
          pageSnapping: false,
          physics: QuranPagePhysics(turn),
          itemCount: 20,
          itemBuilder: (_, i) => Text('$i'),
        ),
      ),
    ),
  ));
  return controller;
}

/// A drag whose speed is lost, as after a late frame.
Future<void> _slowDrag(WidgetTester tester, double dx) async {
  final finger = await tester.startGesture(const Offset(200, 400));
  for (var i = 0; i < 10; i++) {
    await finger.moveBy(Offset(dx / 10, 0), timeStamp: Duration(milliseconds: i * 16));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 60));
  await finger.up(timeStamp: const Duration(seconds: 1));
}

void main() {
  testWidgets('a quarter of the page is enough when the speed is lost', (tester) async {
    final controller = await _pump(tester);
    // The next page is to the left: the finger goes right.
    await _slowDrag(tester, 130);
    await tester.pumpAndSettle();
    expect(controller.page, 11);
    await _slowDrag(tester, -130);
    await tester.pumpAndSettle();
    expect(controller.page, 10);
  });

  testWidgets('a small move goes back to the page', (tester) async {
    final controller = await _pump(tester);
    await _slowDrag(tester, 60);
    await tester.pumpAndSettle();
    expect(controller.page, 10);
  });

  testWidgets('every quick flick turns a page, before the last has settled', (tester) async {
    final controller = await _pump(tester);
    for (var i = 0; i < 5; i++) {
      await tester.flingFrom(const Offset(150, 400), const Offset(100, 0), 1000);
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle();
    expect(controller.page, 15);
  });

  testWidgets('a flick turns one page, however fast', (tester) async {
    final controller = await _pump(tester);
    await tester.flingFrom(const Offset(50, 400), const Offset(300, 0), 8000);
    await tester.pumpAndSettle();
    expect(controller.page, 11);
  });

  testWidgets('a flick back while still holding the page undoes the turn', (tester) async {
    final controller = await _pump(tester);
    final finger = await tester.startGesture(const Offset(100, 400));
    var ms = 0;
    Future<void> move(double dx) async {
      ms += 16;
      await finger.moveBy(Offset(dx, 0), timeStamp: Duration(milliseconds: ms));
      await tester.pump(const Duration(milliseconds: 16));
    }

    for (var i = 0; i < 10; i++) {
      await move(25);
    }
    for (var i = 0; i < 6; i++) {
      await move(-15);
    }
    await finger.up(timeStamp: Duration(milliseconds: ms + 1));
    await tester.pumpAndSettle();
    expect(controller.page, 10);
  });

  testWidgets('a touch without a drag lets the turn end', (tester) async {
    final controller = await _pump(tester);
    await tester.flingFrom(const Offset(150, 400), const Offset(100, 0), 1000);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(const Offset(200, 400));
    await tester.pumpAndSettle();
    expect(controller.page, 11);
  });

  testWidgets('stops at the last page', (tester) async {
    final controller = await _pump(tester);
    controller.jumpToPage(19);
    await tester.pump();
    await tester.flingFrom(const Offset(150, 400), const Offset(100, 0), 1000);
    await tester.pumpAndSettle();
    expect(controller.page, 19);
  });
}
