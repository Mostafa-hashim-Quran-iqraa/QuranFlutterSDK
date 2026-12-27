import '../models/quran_models.dart';

/// Builds the 604 [QuranPageModel]s from the raw DB rows and `quran.json`.
///
/// Pure function so it can run inside a background isolate.
List<QuranPageModel> buildQuranPages({
  required QuranFileResponseModel quranData,
  required List<PageEntity> pages,
  required List<WordEntity> words,
}) {
  final wordsById = {for (final w in words) w.id: w};

  final surahById = <int, SurahModel>{
    for (final s in quranData.suras)
      if (s.id != null) s.id!: s,
  };
  final chapterById = <int, ChapterModel>{
    for (final c in quranData.chapters)
      if (c.id != null) c.id!: c,
  };
  // surahId → (aya number inside the surah → aya)
  final ayaBySurah = <int, Map<int, AyaModel>>{
    for (final entry in surahById.entries)
      entry.key: {
        for (final a in entry.value.ayas)
          if (a.aya != null) a.aya!: a,
      },
  };

  final linesByPage = <int, List<PageEntity>>{};
  for (final line in pages) {
    linesByPage.putIfAbsent(line.pageNumber, () => []).add(line);
  }
  final pageNumbers = linesByPage.keys.toList()..sort();

  final result = <QuranPageModel>[];
  for (final pageNumber in pageNumbers) {
    final lines = linesByPage[pageNumber]!
      ..sort((a, b) => a.lineNumber.compareTo(b.lineNumber));

    var lineSurah = SurahModel.empty;
    var lineChapter = ChapterModel.empty;
    final lineModels = <LineModel>[];

    for (final line in lines) {
      lineSurah = surahById[line.surahNumber] ?? SurahModel.empty;
      lineChapter = chapterById[line.chapterNumber] ?? ChapterModel.empty;

      final wordList = <WordModel>[];
      final first = line.firstWordId;
      final last = line.lastWordId;
      if (first != null && last != null) {
        for (var id = first; id <= last; id++) {
          final word = wordsById[id];
          if (word == null) continue;
          final wordSurah = surahById[word.surah] ?? SurahModel.empty;
          final aya = ayaBySurah[word.surah]?[word.ayah];
          final wordChapter = chapterById[aya?.chapterId] ?? ChapterModel.empty;
          wordList.add(WordModel(
            id: word.id,
            glyph: word.glyphV4 ?? '',
            wordText: word.wordText ?? '',
            location: word.location,
            surahId: word.surah ?? 0,
            surahName: wordSurah.nameAr ?? '',
            chapterId: wordChapter.id ?? 0,
            chapterName: wordChapter.nameAr ?? '',
            ayah: word.ayah ?? 0,
            word: word.word ?? 0,
          ));
        }
      }

      lineModels.add(LineModel(
        lineNumber: line.lineNumber,
        isCentered: line.isCentered == 1,
        surahId: lineSurah.id ?? 0,
        surahName: lineSurah.nameAr ?? '',
        surahLigature: lineSurah.ligature,
        chapterId: lineChapter.id ?? 0,
        chapterName: lineChapter.nameAr ?? '',
        lineType: line.lineType,
        words: wordList,
        basmala: line.lineType == LineModel.lineTypeBasmalah
            ? surahById[line.surahNumber]?.basmala
            : null,
      ));
    }

    result.add(QuranPageModel(
      pageNumber: pageNumber,
      lines: lineModels,
      surahModel: lineSurah,
      chapterModel: lineChapter,
    ));
  }
  return result;
}
