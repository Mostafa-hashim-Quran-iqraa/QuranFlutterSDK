import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';

/// A riwaya's page in a border, with the real database, as in riwaya_test.dart.
const _root = String.fromEnvironment('QURAN_DATA');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (_root.isNotEmpty) QuranLib.setStorageRoot(_root);

  testWidgets('a page of Warsh in a border, with its frames, names and basmala',
      (tester) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final bytes = File('assets/fonts/riwayat/kfgqpc_warsh.ttf').readAsBytesSync();
      await (FontLoader('packages/quran_lib/QuranRiwayaWarsh')
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    });

    const boundary = Key('page');
    final pressed = <(WordModel, Rect)>[];
    final tapped = <WordModel>[];
    Future<List<int>> show({
      QuranPageBorder border = QuranPageBorder.hafs,
      Set<String> hidden = const {},
      List<QuranAyaRange> ranges = const [],
    }) async {
      await tester.pumpWidget(MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: QuranPageCanvasModeScreen(
              quranPagesVersion: QuranConstants.versionWarsh,
              pageToOpen: 2,
              showHeader: false,
              suraFrame: QuranSuraFrame.warsh,
              suraHeaderColor: null,
              pageBorder: border,
              pageBorderColor: const Color(0xFF0000FF),
              highlightColor: Colors.transparent,
              hiddenWordLocations: hidden,
              highlightedRanges: ranges,
              onWordLongPressed: (_, word, rect, _, _, _) => pressed.add((word, rect)),
              onWordClicked: (word, _) => tapped.add(word),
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

    // ABGR, as the bytes come.
    bool isBlue(int c) => (c & 0xFF) < 0x60 && (c >> 16 & 0xFF) > 0xA0;
    int count(List<int> pixels, Rect r, bool Function(int) test) {
      var n = 0;
      for (var y = r.top.ceil(); y < r.bottom.floor(); y++) {
        for (var x = r.left.ceil(); x < r.right.floor(); x++) {
          if (test(pixels[y * 400 + x])) n++;
        }
      }
      return n;
    }

    final framed = await show();
    expect(tester.takeException(), isNull);
    // The border, in its colour, down both sides.
    expect(count(framed, const Rect.fromLTRB(3, 100, 25, 700), isBlue), greaterThan(300));
    expect(count(framed, const Rect.fromLTRB(375, 100, 397, 700), isBlue), greaterThan(300));

    await tester.longPressAt(const Offset(200, 400));
    final (word, place) = pressed.single;
    expect(word.surahId, 2);
    // Inside the border, which is not drawn over.
    expect(place.left, greaterThan(25));
    expect(place.right, lessThan(375));

    final plain = await show(border: QuranPageBorder.none);
    expect(count(plain, const Rect.fromLTRB(0, 100, 8, 700), isBlue), 0);
    pressed.clear();
    await tester.longPressAt(place.center);
    final (same, wider) = pressed.single;
    expect(same, word);
    expect(wider.width, greaterThan(place.width), reason: 'smaller inside a border');

    // A hidden word's place still takes a tap, to show it again.
    await show(hidden: {word.location!});
    tapped.clear();
    await tester.tapAt(place.center);
    expect(tapped.single, word);

    // A range is drawn under the words.
    const green = Color(0xFF00FF00);
    final ranged = await show(ranges: const [QuranAyaRange(2, 1, 2, 5, green)]);
    expect(count(ranged, const Rect.fromLTRB(0, 0, 400, 800), (c) => c == 0xFF00FF00),
        greaterThan(1000));
  }, skip: _root.isEmpty);
}
