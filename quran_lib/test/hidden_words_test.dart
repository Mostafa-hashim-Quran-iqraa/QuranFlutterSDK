import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';

/// With the Mushaf's real files, as in full_mushaf_test.dart. In a file of its
/// own: the fonts load once, with the clock of the first widget test.
const _root = String.fromEnvironment('QURAN_DATA');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (_root.isNotEmpty) QuranLib.setStorageRoot(_root);

  testWidgets('hidden words leave their places empty, and one word is focused',
      (tester) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pages = await tester.runAsync(QuranLib.repository.getQuranPages);
    final words = [
      for (final line in pages![99].lines)
        for (final word in line.words) word,
    ];
    const boundary = Key('page');
    const focusColor = Color(0xFF00FF00);
    final places = <String, Rect>{};
    Future<List<int>> show({
      Set<String> hidden = const {},
      Set<String> errors = const {},
      String? focused,
      double scale = 1,
    }) async {
      await tester.pumpWidget(MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: QuranPageCanvasModeScreen(
              pageToOpen: 100,
              fontScale: scale,
              highlightColor: Colors.transparent,
              hiddenWordLocations: hidden,
              errorWordLocations: errors,
              errorBackgroundColor: focusColor,
              focusedWordLocation: focused,
              focusedWordColor: focusColor,
              onWordLongPressed: (_, word, rect, _, _, _) =>
                  places[word.location!] = rect,
            ),
          ),
        ),
      ));
      final page = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
      Future<List<int>?> picture() => tester.runAsync(() async {
            final image = await page.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
            image.dispose();
            return data!.buffer.asUint32List().toList();
          });
      // Until the page is there and nothing on it moves.
      var pixels = <int>[];
      for (var tries = 0; tries < 20; tries++) {
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 130));
        }
        final now = (await picture())!;
        if (now.toSet().length > 10 && listEquals(now, pixels)) return now;
        pixels = now;
      }
      return pixels;
    }

    const white = 0xFFFFFFFF;
    int ink(List<int> pixels, Rect r) {
      var n = 0;
      for (var y = r.top.ceil(); y < r.bottom.floor(); y++) {
        for (var x = r.left.ceil(); x < r.right.floor(); x++) {
          if (pixels[y * 400 + x] != white) n++;
        }
      }
      return n;
    }

    final whole = await show();
    await tester.longPressAt(const Offset(200, 300));
    final MapEntry(key: hidden, value: place) = places.entries.single;
    final without = await show(hidden: {hidden});
    final middle = place.deflate(place.width / 4);
    expect(ink(whole, middle), greaterThan(20));
    expect(ink(without, middle), 0);
    // A line of other words, far from it, is as it was.
    const other = Rect.fromLTRB(10, 500, 390, 560);
    expect(ink(whole, other), greaterThan(200));
    expect(ink(without, other), closeTo(ink(whole, other), ink(whole, other) * 0.1));

    // Only the names over the page and its number are left.
    final none = await show(hidden: {for (final w in words) w.location!});
    expect(ink(none, const Rect.fromLTRB(0, 40, 400, 760)), 0);
    expect(await show(), whole);

    // The word being read, and one with a mistake, have a background.
    for (final marked in [await show(focused: hidden), await show(errors: {hidden})]) {
      final green = [
        for (var i = 0; i < marked.length; i++)
          if (marked[i] == 0xFF00FF00) i,
      ];
      expect(green, isNotEmpty);
      for (final i in green) {
        expect(place.inflate(1).contains(Offset(i % 400, i ~/ 400 + 0.0)), isTrue);
      }
    }
    // A hidden word is not told of by its mistake.
    expect(await show(hidden: {hidden}, errors: {hidden}), without);

    // The enlarged page goes to the word, and back.
    double scrolled() => tester
        .state<ScrollableState>(find.descendant(
            of: find.byType(SingleChildScrollView), matching: find.byType(Scrollable)))
        .position
        .pixels;
    await show(scale: 2, focused: words.last.location);
    expect(scrolled(), greaterThan(500));
    await show(scale: 2, focused: words.first.location);
    expect(scrolled(), 0);
  }, skip: _root.isEmpty);
}
