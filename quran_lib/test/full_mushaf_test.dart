import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';
import 'package:quran_lib/src/presentation/canvas/quran_page_layout.dart';
import 'package:quran_lib/src/presentation/canvas/quran_page_painter.dart';

/// Checks the whole Mushaf with its real files, which are not in the repo.
/// Point it at a folder the SDK has downloaded to:
///
///     flutter test --dart-define=QURAN_DATA=<folder>
const _root = String.fromEnvironment('QURAN_DATA');

QuranPageStyle _style(String family) => QuranPageStyle(
      fontFamily: family,
      textSize: baseTextSize,
      fontColor: Colors.black,
      highlightColor: Colors.blue,
      ayahNumberColor: Colors.red,
      suraHeaderColor: Colors.green,
      suraNameColor: Colors.green,
      bookmarkHighlightColor: Colors.blue,
      errorHighlightColor: Colors.red,
      isBold: false,
      highlightType: QuranConstants.highlightTypeWord,
      horizontalPadding: 10,
    );

void main() {
  final skip = _root.isEmpty ? 'needs --dart-define=QURAN_DATA=<folder>' : false;
  TestWidgetsFlutterBinding.ensureInitialized();
  if (_root.isNotEmpty) QuranLib.setStorageRoot(_root);

  test('no word is lost, repeated, reordered or off the screen at any size', () async {
    final pages = await QuranLib.repository.getQuranPages();
    final storage = await QuranLib.storage();
    expect(pages, hasLength(604));

    var words = 0;
    final problems = <String>[];
    for (final page in pages) {
      final n = page.pageNumber;
      final file = storage.pageFontFile(QuranConstants.versionKingFahd1441, n)!;
      final family = 'p$n';
      await (FontLoader(family)
            ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync()))))
          .load();
      final widths = <String, double>{};
      double measure(WordModel word) => widths.putIfAbsent(
          word.glyph,
          () {
            final shaped = QuranShapedWord(word, _style(family));
            final width = shaped.width;
            shaped.dispose();
            return width;
          });

      final ids = [for (final l in page.lines) for (final w in l.words) w.id];
      words += ids.length;
      for (final size in const [Size(300, 480), Size(340, 560), Size(373, 640), Size(748, 900)]) {
        for (final scale in const [1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0]) {
          final at = 'page $n, $size, scale $scale';
          final layout = QuranPageLayout.compute(
              page: page, size: size, measure: measure, fontScale: scale);
          final laidOut = [for (final l in layout.lines) for (final w in l.line.words) w.id];
          if (!listEquals(laidOut, ids)) problems.add('$at: words differ');
          if (!listEquals([for (final (w, _) in layout.hitRects) w.id], ids)) {
            problems.add('$at: tap areas differ');
          }
          for (final (w, r) in layout.hitRects) {
            if (r.left < -0.5 || r.right > size.width + 0.5 ||
                r.top < -0.5 || r.bottom > layout.size.height + 0.5) {
              problems.add('$at: ${w.location} is outside: $r');
            }
          }
          final headings = [for (final l in page.lines) if (l.words.isEmpty) l.lineType];
          if (!listEquals(
              [for (final l in layout.lines) if (l.line.words.isEmpty) l.line.lineType],
              headings)) {
            problems.add('$at: headings differ');
          }
        }
      }
    }
    expect(problems.take(10), isEmpty, reason: '${problems.length} problems');
    expect(words, 83668);
  }, skip: skip, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('an enlarged page scrolls, and a long press finds its word', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(QuranLib.repository.getQuranPages);
    Rect? pressed;
    var taps = 0;
    Future<void> show({int aya = -1}) async {
      await tester.pumpWidget(MaterialApp(
        home: Material(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: QuranPageCanvasModeScreen(
              pageToOpen: 100,
              fontScale: 2,
              surahIdToHighlight: aya == -1 ? -1 : 4,
              ayaNumberInSuraToHighlight: aya,
              onWordLongPressed: (_, _, rect, _, _, _) => pressed = rect,
              onPageTap: () => taps++,
            ),
          ),
        ),
      ));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await show();
    final scroll = find.byType(SingleChildScrollView);
    ScrollPosition position() => tester
        .state<ScrollableState>(find.descendant(of: scroll, matching: find.byType(Scrollable)))
        .position;
    await tester.drag(scroll, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(position().pixels, greaterThan(200));

    const finger = Offset(330, 300);
    await tester.longPressAt(finger);
    expect(pressed, isNotNull);
    expect(pressed!.top, lessThanOrEqualTo(finger.dy));
    expect(pressed!.bottom, greaterThanOrEqualTo(finger.dy));
    await tester.tapAt(finger);
    await tester.pump();
    expect(taps, 1);

    // The last aya of the page is brought into view.
    position().jumpTo(0);
    await show(aya: 140);
    expect(position().pixels, greaterThan(500));
  }, skip: _root.isEmpty);

  test('the quarters are where the Mushaf prints ۞, or a surah starts', () async {
    final data = await QuranLib.repository.getQuranData();
    final quarters = await QuranLib.search.getQuarters();
    expect(quarters.map((q) => q.number), [for (var i = 1; i <= 240; i++) i]);
    final starts = {for (final q in quarters) (q.surahId, q.aya)};
    for (final surah in data.suras) {
      for (final aya in surah.ayas) {
        final marked = (aya.text ?? '').contains('۞');
        final isStart = starts.contains((surah.id, aya.aya));
        if (marked) expect(isStart, isTrue, reason: '${surah.id}:${aya.aya}');
        if (isStart) expect(marked || aya.aya == 1, isTrue, reason: '${surah.id}:${aya.aya}');
      }
    }
    for (final juz in data.chapters) {
      expect(quarters[(juz.id! - 1) * 8].page, juz.pageNumber, reason: 'juz ${juz.id}');
    }
  }, skip: skip);

  test('no surah name misses its hamza', () async {
    final names = [for (final s in await QuranLib.search.getSurahList()) s.surahNameAr];
    expect(names, hasLength(114));
    expect(names, containsAll(['آل عمران', 'الأنعام', 'النبأ', 'الإخلاص']));
    expect(names, isNot(contains('ال عمران')));
  }, skip: skip);
}

bool listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
