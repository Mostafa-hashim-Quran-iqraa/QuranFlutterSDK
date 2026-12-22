import 'package:quran_lib/src/data/quran_index_builder.dart';
import 'package:quran_lib/src/data/quran_page_builder.dart';
import 'package:quran_lib/src/data/quran_quarters.dart';
import 'package:quran_lib/src/models/quran_models.dart';
import 'package:quran_lib/src/presentation/canvas/quran_page_layout.dart';
import 'package:quran_lib/src/presentation/canvas/quran_page_painter.dart';
import 'package:quran_lib/src/util/arabic_utils.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

QuranFileResponseModel _fixture() => QuranFileResponseModel.fromJson({
      'suras': [
        {
          'id': 1,
          'chapter_id': 1,
          'name_ar': 'الفاتحة',
          'ligature': 'surah001',
          'page_number': 1,
          'aya_numbers': 7,
          'chapters': [
            {'id': 1, 'name_ar': 'الجزء الأول', 'page_number': 1},
          ],
          'ayas': [
            {'id': 1, 'chapter_id': 1, 'sura': 1, 'aya': 1, 'page': 1,
              'text': 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ', 'aya_text': 'بسم الله الرحمن الرحيم'},
            {'id': 4, 'chapter_id': 1, 'sura': 1, 'aya': 4, 'page': 1,
              'text': 'مَٰلِكِ يَوۡمِ ٱلدِّينِ', 'aya_text': 'مالك يوم الدين'},
          ],
        },
        {
          'id': '2', // ids arrive as strings in some data sets
          'chapter_id': 1,
          'name_ar': 'البقرة',
          'ligature': 'surah002',
          'page_number': 2,
          'aya_numbers': 286,
          'chapters': [
            {'id': 1, 'name_ar': 'الجزء الأول', 'page_number': 2},
            {'id': 2, 'name_ar': 'الجزء الثاني', 'page_number': 22},
          ],
          'ayas': [
            {'id': 8, 'chapter_id': 1, 'sura': 2, 'aya': 1, 'page': 2,
              'text': 'الٓمٓ', 'aya_text': 'الم'},
            {'id': 149, 'chapter_id': 2, 'sura': 2, 'aya': 142, 'page': 22,
              'text': 'سَيَقُولُ ٱلسُّفَهَآءُ', 'aya_text': 'سيقول السفهاء'},
          ],
        },
      ],
      'chapters': [
        {'id': 1, 'name_ar': 'الجزء الأول', 'page_number': 1, 'first_aya_id': 1},
        {'id': 2, 'name_ar': 'الجزء الثاني', 'page_number': 22, 'first_aya_id': 149},
      ],
    });

void main() {
  group('arabic utils', () {
    test('toArabicNumber', () {
      expect(toArabicNumber(604), '٦٠٤');
      expect(toArabicNumber(0), '٠');
    });

    test('stripTashkeel removes marks and tatweel and collapses spaces', () {
      expect(stripTashkeel('  بِسۡمِ   ٱللَّهِ  '), 'بسم ٱلله');
      expect(stripTashkeel('الـرحمن'), 'الرحمن');
    });

    test('normalizeSearchQuery drops the copied citation line', () {
      expect(normalizeSearchQuery('مَٰلِكِ يَوۡمِ ٱلدِّينِ\nسورة الفاتحة - آية 4'),
          'ملك يوم ٱلدين');
    });

    test('WordModel.isAyahNumber', () {
      WordModel w(String t) => WordModel(id: 1, glyph: 'x', wordText: t, surahId: 1,
          surahName: '', chapterId: 1, chapterName: '', ayah: 1, word: 1);
      expect(w('١٢').isAyahNumber, isTrue);
      expect(w('بسم').isAyahNumber, isFalse);
      expect(w('').isAyahNumber, isFalse);
    });
  });

  group('search', () {
    final data = _fixture();

    test('matches simplified text', () {
      final r = searchAyasIn(data, 'مالك يوم');
      expect(r, hasLength(1));
      expect(r.single.aya, 4);
      expect(r.single.surah?.nameAr, 'الفاتحة');
    });

    test('matches text pasted from the Mushaf (Uthmani rasm + citation)', () {
      final r = searchAyasIn(data, 'مَٰلِكِ يَوۡمِ ٱلدِّينِ\nسورة الفاتحة - آية 4');
      expect(r.map((a) => a.id), [4]);
    });

    test('short queries return nothing', () {
      expect(searchAyasIn(data, 'م'), isEmpty);
      expect(searchAyasIn(data, '  '), isEmpty);
    });
  });

  group('index', () {
    final data = _fixture();

    test('juz index has 30 entries with surahs sorted by page', () {
      final juz = buildJuzIndex(data);
      expect(juz, hasLength(30));
      expect(juz[0].juzNameAr, 'الجزء الأول');
      expect(juz[0].surahs.map((s) => s.surahId), [1, 2]);
      expect(juz[1].surahs.single.surahId, 2);
      expect(juz[1].surahs.single.page, 22);
      // the preview is the aya that opens juz 2, not the surah's first aya
      expect(juz[1].surahs.single.firstAyaText, 'سَيَقُولُ ٱلسُّفَهَآءُ');
      expect(juz[29].surahs, isEmpty);
    });

    test('surah list', () {
      final list = buildSurahList(data);
      expect(list.map((s) => s.surahId), [1, 2]);
      expect(list[1].ayaCount, 286);
      expect(list[1].page, 2);
    });
  });

  test('surah names get their hamza', () {
    String? name(String n) => SurahModel.fromJson({'name_ar': n}).nameAr;
    expect(name('ال عمران'), 'آل عمران');
    expect(name('الانعام'), 'الأنعام');
    expect(name('البقرة'), 'البقرة');
  });

  test('a quarter knows its juz and hizb', () {
    final quarters = buildQuarters(_fixture());
    expect(quarters.map((q) => (q.surahId, q.aya, q.page)), [(1, 1, 1), (2, 142, 22)]);
    final second = quarters.last;
    expect(second.number, 9);
    expect((second.juzId, second.hizbId, second.numberInJuz, second.numberInHizb), (2, 3, 1, 1));
  });

  group('page layout', () {
    WordModel word(int id, {String text = 'x', String glyph = 'x'}) => WordModel(
        id: id, glyph: glyph, wordText: text, surahId: 1, surahName: '',
        chapterId: 1, chapterName: '', ayah: 1, word: id, location: '1:1:$id');
    LineModel line(int n, List<WordModel> words, {String type = 'ayah', bool centered = false}) =>
        LineModel(lineNumber: n, isCentered: centered, surahId: 1, surahName: '',
            surahLigature: '', chapterId: 1, chapterName: '', lineType: type, words: words);
    QuranPageLayout layout(List<LineModel> lines, double scale) => QuranPageLayout.compute(
          page: QuranPageModel(pageNumber: 1, lines: lines,
              surahModel: SurahModel.empty, chapterModel: ChapterModel.empty),
          size: const Size(300, 640),
          measure: (_) => 40,
          fontScale: scale,
        );
    List<List<int>> rows(QuranPageLayout l) =>
        [for (final line in l.lines) [for (final w in line.line.words) w.id]];

    final page = [
      line(1, const [], type: LineModel.lineTypeSurahName),
      line(2, const [], type: LineModel.lineTypeBasmalah),
      line(3, [for (var i = 1; i <= 7; i++) word(i)]),
      line(4, [for (var i = 8; i <= 13; i++) word(i), word(14, text: '١')]),
    ];

    test('keeps the Mushaf lines at a scale of 1', () {
      final l = layout(page, 1);
      expect(rows(l), [<int>[], <int>[], [1, 2, 3, 4, 5, 6, 7], [8, 9, 10, 11, 12, 13, 14]]);
      expect(l.size, const Size(300, 640));
    });

    test('flows the words into more lines above it', () {
      final l = layout(page, 2);
      expect(rows(l), [
        <int>[], <int>[], [1, 2, 3], [4, 5, 6], [7, 8, 9], [10, 11, 12],
        [13, 14], // the aya's number stays with its last word
      ]);
      for (final (_, rect) in l.hitRects) {
        expect(rect.left, greaterThanOrEqualTo(-0.01));
        expect(rect.right, lessThanOrEqualTo(300.01));
      }
    });

    test('grows past the screen when the lines do not fit', () {
      final l = layout([for (var n = 1; n <= 15; n++)
        line(n, [for (var i = 0; i < 7; i++) word(n * 10 + i)])], 2);
      expect(l.size.height, greaterThan(640));
      expect(l.hitRects.last.$2.bottom, closeTo(l.size.height, 0.01));
    });

    test('squeezes a word wider than the screen instead of cutting it', () {
      final l = layout([line(1, [word(1)])], 10);
      expect(l.hitRects.single.$2.left, closeTo(0, 0.01));
      expect(l.hitRects.single.$2.right, closeTo(300, 0.01));
    });

    test('draws only the ۞ apart', () {
      expect(quranGlyphParts(word(1, text: '۞ إِنَّ', glyph: 'ab')), ['a', 'b']);
      expect(quranGlyphParts(word(1, text: 'ٱلنُّورَۖ', glyph: 'ab')), ['ab']);
    });
  });

  group('page builder', () {
    test('builds lines, words and the page header', () {
      final data = _fixture();
      final pages = buildQuranPages(
        quranData: data,
        pages: const [
          // out of order on purpose
          PageEntity(pageNumber: 2, lineNumber: 2, lineType: 'ayah', isCentered: 1,
              firstWordId: 3, lastWordId: 3, surahNumber: 2, chapterNumber: 1),
          PageEntity(pageNumber: 2, lineNumber: 1, lineType: 'surah_name', isCentered: 1,
              surahNumber: 2, chapterNumber: 1),
          PageEntity(pageNumber: 1, lineNumber: 1, lineType: 'ayah', isCentered: 0,
              firstWordId: 1, lastWordId: 2, surahNumber: 1, chapterNumber: 1),
        ],
        words: const [
          WordEntity(id: 1, location: '1:1:1', surah: 1, ayah: 1, word: 1,
              glyphV4: 'a', wordText: 'بِسۡمِ'),
          WordEntity(id: 2, location: '1:1:2', surah: 1, ayah: 1, word: 2,
              glyphV4: 'b', wordText: '١'),
          WordEntity(id: 3, location: '2:142:1', surah: 2, ayah: 142, word: 1,
              glyphV4: 'c', wordText: 'سَيَقُولُ'),
        ],
      );

      expect(pages.map((p) => p.pageNumber), [1, 2]);
      final page2 = pages[1];
      expect(page2.lines.map((l) => l.lineNumber), [1, 2]);
      expect(page2.lines.first.lineType, LineModel.lineTypeSurahName);
      expect(page2.lines.first.words, isEmpty);
      expect(page2.lines.first.surahLigature, 'surah002');
      expect(page2.surahModel.nameAr, 'البقرة');

      final word = page2.lines[1].words.single;
      expect(word.surahName, 'البقرة');
      // aya 142 of surah 2 belongs to juz 2
      expect(word.chapterId, 2);
      expect(word.chapterName, 'الجزء الثاني');

      expect(pages[0].lines.single.isCentered, isFalse);
      expect(pages[0].lines.single.words.map((w) => w.glyph), ['a', 'b']);
    });
  });
}
