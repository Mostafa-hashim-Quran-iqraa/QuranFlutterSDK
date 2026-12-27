import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';
import 'package:quran_lib/src/data/quran_database.dart';
import 'package:quran_lib/src/presentation/canvas/quran_page_layout.dart';
import 'package:quran_lib/src/presentation/quran_page_border.dart';
import 'package:quran_lib/src/util/arabic_utils.dart';

void main() {
  group('aya range', () {
    const range = QuranAyaRange(2, 280, 4, 3, Colors.red);

    test('holds both ends and every surah between them', () {
      for (final (surah, aya) in const [(2, 280), (2, 285), (3, 1), (3, 200), (4, 1), (4, 3)]) {
        expect(range.contains(surah, aya), isTrue, reason: '$surah:$aya');
      }
    });

    test('leaves out what is before and after', () {
      for (final (surah, aya) in const [(1, 7), (2, 279), (4, 4), (5, 1)]) {
        expect(range.contains(surah, aya), isFalse, reason: '$surah:$aya');
      }
    });

    test('an end before the start holds nothing', () {
      const reversed = QuranAyaRange(2, 5, 2, 3, Colors.red);
      expect([for (var a = 1; a <= 10; a++) reversed.contains(2, a)], everyElement(isFalse));
    });
  });

  group('page border layout', () {
    // Corner, depth and repeat of the borders' images.
    const designs = [(212, 110, 149), (334, 110, 265), (349, 110, 274), (382, 110, 636),
        (199, 110, 129), (131, 110, 151)];

    test('whole repeats fill the sides, hardly stretched, on every screen', () {
      const screens = [(720, 1250), (1080, 1900), (1440, 2700), (2100, 900), (1600, 2300),
          (1080, 1080), (360, 620)];
      for (final (width, height) in screens) {
        for (final (corner, depth, repeat) in designs) {
          final wanted = (width < height ? width : height) * 0.055;
          final layout = QuranPageBorderLayout.compute(
            width: width.toDouble(),
            height: height.toDouble(),
            cornerSize: corner.toDouble(),
            sideDepth: depth.toDouble(),
            sideRepeat: repeat.toDouble(),
            wantedDepth: wanted,
          );
          final at = '$width x $height, $corner';
          expect((layout.depth / wanted - 1).abs(), lessThan(0.15), reason: at);
          final whole = repeat * layout.corner / corner;
          for (final (edges, length) in [(layout.columns, width), (layout.rows, height)]) {
            expect(edges.first, closeTo(layout.corner, 1e-9), reason: at);
            expect(edges.last, closeTo(length - layout.corner, 1e-9), reason: at);
            for (var i = 1; i < edges.length; i++) {
              final stretch = (edges[i] - edges[i - 1]) / whole;
              expect(stretch, inInclusiveRange(0.8, 1.25), reason: '$at: stretched');
            }
          }
        }
      }
    });

    test('the corners of a very small page do not cross', () {
      for (final (corner, depth, repeat) in designs) {
        final layout = QuranPageBorderLayout.compute(
          width: 60,
          height: 90,
          cornerSize: corner.toDouble(),
          sideDepth: depth.toDouble(),
          sideRepeat: repeat.toDouble(),
          wantedDepth: 10,
        );
        expect(layout.corner * 2, lessThanOrEqualTo(60));
        expect(layout.rows.last, closeTo(90 - layout.corner, 1e-9));
      }
    });
  });

  group('page layout', () {
    WordModel word(int id, {String text = 'x'}) => WordModel(
        id: id, glyph: 'x', wordText: text, surahId: 1, surahName: '',
        chapterId: 1, chapterName: '', ayah: 1, word: id, location: '1:1:$id');
    LineModel line(int n, List<WordModel> words, {bool centered = false}) => LineModel(
        lineNumber: n, isCentered: centered, surahId: 1, surahName: '', surahLigature: '',
        chapterId: 1, chapterName: '', lineType: 'ayah', words: words);
    QuranPageLayout layout(List<LineModel> lines, {double gap = wordGapPx}) =>
        QuranPageLayout.compute(
          page: QuranPageModel(pageNumber: 1, lines: lines,
              surahModel: SurahModel.empty, chapterModel: ChapterModel.empty),
          size: const Size(300, 640),
          measure: (_) => 40,
          wordGap: gap,
        );

    test('takes the nearest word between two, and none beside the line', () {
      final l = layout([line(1, [for (var i = 1; i <= 5; i++) word(i)])]);
      final rects = [for (final (_, r) in l.hitRects) r];
      final (right, left) = (rects[0], rects[1]);
      expect(right.left - left.right, greaterThan(1));
      final y = rects.first.top + 1;
      expect(l.wordAt(Offset(right.left - 0.1, y))!.id, 1);
      expect(l.wordAt(Offset(left.right + 0.1, y))!.id, 2);
      expect(l.wordAt(Offset(300.5, y)), isNull);
      expect(l.wordAt(const Offset(150, 1)), isNull);
    });

    test('a centred line of a text font keeps its wider gap', () {
      final centred = [line(1, [word(1), word(2), word(3)], centered: true)];
      final rects = [for (final (_, r) in layout(centred, gap: 4).hitRects) r];
      expect(rects[0].left - rects[1].right, closeTo(4, 1e-9));
      expect(rects[1].left - rects[2].right, closeTo(4, 1e-9));
      expect(rects[0].right - 300 / 2, closeTo(150 - rects[2].left, 1e-9));
    });

    test('a full line is squeezed so that the gaps still fit', () {
      final full = [line(1, [for (var i = 1; i <= 7; i++) word(i)])];
      final rects = [for (final (_, r) in layout(full, gap: 4).hitRects) r];
      expect(rects.first.right, closeTo(300, 1e-9));
      expect(rects.last.left, closeTo(0, 1e-9));
    });
  });

  group('riwaya text', () {
    test('the number of an aya is its Arabic digits', () {
      expect(riwayaWordText(String.fromCharCode(0xFC00), 1), '١');
      expect(riwayaWordText(String.fromCharCode(0xFC00 + 285), 286), '٢٨٦');
    });

    test('a word loses its variation selectors, and its quarter mark stands apart', () {
      expect(riwayaWordText('بِسْ\uFE00مِ', 1), 'بِسْمِ');
      expect(riwayaWordText('۞وَإِذَا', 3), '۞ وَإِذَا');
    });

    test("a copied aya's number and citation are left out of the search", () {
      expect(normalizeSearchQuery('ٱلْحَمْدُ لِلَّهِ ٢\nسورة الفاتحة - آية 2'), 'ٱلحمد لله');
      expect(normalizeSearchQuery('الحمد 12 '), 'الحمد');
    });
  });
}
