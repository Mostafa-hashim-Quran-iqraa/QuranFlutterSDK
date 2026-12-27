import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';
import 'package:quran_lib/src/data/quran_database.dart';
import 'package:quran_lib/src/data/quran_riwaya.dart';
import 'package:quran_lib/src/presentation/canvas/quran_page_layout.dart';
import 'package:quran_lib/src/presentation/canvas/quran_page_painter.dart';
import 'package:quran_lib/src/presentation/quran_pages_controller.dart';
import 'package:quran_lib/src/util/arabic_utils.dart';

/// [full_mushaf_test] for the other riwayat, on a folder the SDK has
/// downloaded its database of version 2 to:
///
///     flutter test --dart-define=QURAN_DATA=<folder>
const _root = String.fromEnvironment('QURAN_DATA');

/// Words and numbered ayas of each riwaya.
const _counts = {
  Riwaya.warsh: (83639, 6214),
  Riwaya.qalun: (83639, 6214),
  Riwaya.shubah: (83666, 6236),
  Riwaya.duri: (83642, 6217),
  Riwaya.susi: (83642, 6217),
};

QuranPageStyle _style(Riwaya riwaya, double textSize) => QuranPageStyle(
      fontFamily: riwayaFontFamily(riwaya),
      textSize: textSize,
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
      isTextFont: true,
    );

Future<void> _loadFont(Riwaya riwaya) async {
  final bytes = File('assets/fonts/riwayat/kfgqpc_${riwaya.key}.ttf').readAsBytesSync();
  await (FontLoader(riwayaFontFamily(riwaya))
        ..addFont(Future.value(ByteData.sublistView(bytes))))
      .load();
}

void main() {
  final skip = _root.isEmpty ? 'needs --dart-define=QURAN_DATA=<folder>' : false;
  TestWidgetsFlutterBinding.ensureInitialized();
  if (_root.isNotEmpty) QuranLib.setStorageRoot(_root);

  test('the database is ready for every riwaya', () async {
    final storage = await QuranLib.storage();
    for (final riwaya in Riwaya.values) {
      expect(storage.isDbReady(riwaya.version), isTrue, reason: riwaya.key);
      expect(storage.isDataReady(riwaya.version), isTrue, reason: 'needs no quran.json');
    }
  }, skip: skip);

  for (final MapEntry(key: riwaya, value: (wordCount, ayaCount)) in _counts.entries) {
    group(riwaya.key, () {
      test('no word is lost, repeated, reordered or off the screen at any size', () async {
        await _loadFont(riwaya);
        final pages = await QuranLib.repository.getQuranPages(version: riwaya.version);
        expect(pages, hasLength(604));
        final widths = <String, double>{};
        double measure(WordModel word) => widths.putIfAbsent(word.glyph, () {
              final shaped = QuranShapedWord(word, _style(riwaya, baseTextSize));
              final width = shaped.width;
              shaped.dispose();
              return width;
            });

        var words = 0;
        final ayas = <(int, int)>{};
        final problems = <String>[];
        for (final page in pages) {
          final all = [for (final l in page.lines) ...l.words];
          words += all.length;
          for (final w in all) {
            if (w.isAyahNumber) ayas.add((w.surahId, w.ayah));
            if (w.chapterId == 0) problems.add('${w.location} has no juz');
          }
          final ids = [for (final w in all) w.id];
          for (final size in const [Size(300, 480), Size(373, 640), Size(748, 900)]) {
            for (final scale in const [1.0, 1.5, 2.0, 3.0]) {
              final at = 'page ${page.pageNumber}, $size, scale $scale';
              final layout = QuranPageLayout.compute(
                page: page,
                size: size,
                fontScale: scale,
                wordGap: baseTextSize * textFontWordGap,
                minReflowGap: textFontWordGap,
                measure: measure,
              );
              final placed = [for (final (w, _) in layout.hitRects) w.id];
              if (!listEquals(placed, ids)) problems.add('$at: words differ');
              for (final (w, rect) in layout.hitRects) {
                if (rect.left < -0.5 || rect.right > size.width + 0.5) {
                  problems.add('$at: ${w.location} is outside');
                }
              }
            }
          }
        }
        expect(problems.take(10), isEmpty, reason: '${problems.length} problems');
        expect(words, wordCount);
        expect(ayas, hasLength(ayaCount));
      }, skip: skip);

      test('the surahs have their names, frames and basmalas', () async {
        final data = await QuranLib.repository.getQuranData(version: riwaya.version);
        expect(data.suras, hasLength(114));
        expect(data.chapters, hasLength(30));
        expect(data.suras[2].nameAr, 'آل عمران');
        for (final surah in data.suras) {
          expect(surah.ligature, startsWith('سُورَةُ'), reason: '${surah.id}');
          // Shu'bah counts the Fatiha's basmala as its first aya, as Hafs does.
          final ownAya = riwaya == Riwaya.shubah && surah.id == 1;
          expect(surah.basmala == null, surah.id == 9 || ownAya, reason: '${surah.id}');
          expect(surah.chapters, isNotEmpty, reason: '${surah.id}');
        }
        final pages = await QuranLib.repository.getQuranPages(version: riwaya.version);
        final basmalas = [
          for (final p in pages)
            for (final l in p.lines)
              if (l.lineType == LineModel.lineTypeBasmalah) l.basmala,
        ];
        expect(basmalas, isNotEmpty);
        expect(basmalas, everyElement(isNotNull));
      }, skip: skip);

      test('the quarters are found, and every juz starts with one', () async {
        final data = await QuranLib.repository.getQuranData(version: riwaya.version);
        final quarters = await QuranLib.search.getQuarters(version: riwaya.version);
        expect([for (final q in quarters) q.number], [for (var i = 1; i <= 240; i++) i]);
        for (final juz in data.chapters) {
          expect(quarters[(juz.id! - 1) * 8].page, juz.pageNumber, reason: 'juz ${juz.id}');
        }
        expect(quarters.where((q) => q.firstAyaText.contains('۞')), isEmpty);
      }, skip: skip);

      test('an aya copied from its page is found by the search', () async {
        final storage = await QuranLib.storage();
        final data = await QuranLib.repository.getQuranData(version: riwaya.version);
        final texts = {
          for (final s in data.suras)
            for (final a in s.ayas) (s.id, a.aya): stripTashkeel(a.text ?? ''),
        };
        final byAya = <(int?, int?), List<String>>{};
        for (final w in QuranDatabase.readWords(storage.dbFile.path, riwaya)) {
          byAya.putIfAbsent((w.surah, w.ayah), () => []).add(w.wordText ?? '');
        }
        final lost = [
          for (final MapEntry(key: aya, value: words) in byAya.entries)
            if (normalizeSearchQuery('${words.join(' ')}\nسورة') case final q
                when q.length < 2 || !texts[aya]!.contains(q))
              aya,
        ];
        expect(lost.take(10), isEmpty, reason: '${lost.length} lost');
        final found = await QuranLib.search.searchAyas('اُ۬لْحَمْدُ', version: riwaya.version);
        expect(found, isNotEmpty);
      }, skip: skip);
    });
  }
}
