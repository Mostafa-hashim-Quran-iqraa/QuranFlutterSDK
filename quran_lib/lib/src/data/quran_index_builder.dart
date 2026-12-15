import '../models/quran_models.dart';
import '../util/arabic_utils.dart';

/// Maximum number of results returned by [searchAyasIn].
const maxSearchResults = 30;

/// Searches [data] for [query].
///
/// The query is checked against `aya_text` (simplified spelling, for a typed
/// query) and against `text` with its tashkeel stripped (for a query pasted
/// from the Mushaf, still in Uthmani rasm). Returns at most 30 ayas, each with
/// its [AyaModel.surah] filled. Queries shorter than 2 letters return nothing.
List<AyaModel> searchAyasIn(QuranFileResponseModel data, String query) {
  final normalized = normalizeSearchQuery(query);
  if (normalized.length < 2) return const [];
  final results = <AyaModel>[];
  for (final surah in data.suras) {
    for (final aya in surah.ayas) {
      final matches = (aya.ayaText ?? '').contains(normalized) ||
          stripTashkeel(aya.text ?? '').contains(normalized);
      if (matches) {
        results.add(aya.copyWith(surah: surah));
        if (results.length >= maxSearchResults) return results;
      }
    }
  }
  return results;
}

/// 30 juz entries, each with the surahs that appear in it, sorted by page.
List<JuzIndexItem> buildJuzIndex(QuranFileResponseModel data) {
  // juzId → global id of the aya that opens the juz
  final juzFirstAyaId = <int, int>{
    for (final c in data.chapters)
      if (c.id != null && (c.firstAyaId ?? 0) > 0) c.id!: c.firstAyaId!,
  };

  final juzSurahs = <int, List<SurahIndexEntry>>{};
  for (final surah in data.suras) {
    final surahId = surah.id;
    if (surahId == null) continue;
    final ayaTextById = <int, String>{
      for (final a in surah.ayas)
        if (a.id != null && a.text != null) a.id!: a.text!,
    };
    final fallbackText = surah.ayas.isEmpty ? '' : (surah.ayas.first.text ?? '');

    for (final juzEntry in surah.chapters) {
      final juzId = juzEntry.id;
      if (juzId == null || juzId < 1 || juzId > 30) continue;
      final pageNumber = juzEntry.pageNumber;
      final pageInJuz = (pageNumber != null && pageNumber > 0)
          ? pageNumber
          : (surah.pageNumber ?? 1);
      // Text of the aya that opens this juz if it belongs to this surah,
      // otherwise the surah's own first aya.
      final firstId = juzFirstAyaId[juzId];
      final previewText =
          (firstId != null ? ayaTextById[firstId] : null) ?? fallbackText;
      juzSurahs.putIfAbsent(juzId, () => []).add(SurahIndexEntry(
            surahId: surahId,
            surahNameAr: surah.nameAr ?? '',
            firstAyaText: previewText,
            page: pageInJuz,
          ));
    }
  }

  return [
    for (var juzId = 1; juzId <= 30; juzId++)
      JuzIndexItem(
        juzId: juzId,
        juzNameAr: data.chapters
                .where((c) => c.id == juzId)
                .map((c) => c.nameAr)
                .firstOrNull ??
            '',
        surahs: [...?juzSurahs[juzId]]..sort((a, b) => a.page.compareTo(b.page)),
      ),
  ];
}

/// All surahs as a flat list sorted by number.
List<SurahListItem> buildSurahList(QuranFileResponseModel data) {
  final list = [
    for (final s in data.suras)
      if (s.id != null)
        SurahListItem(
          surahId: s.id!,
          surahNameAr: s.nameAr ?? '',
          ayaCount: s.ayaNumbers ?? 0,
          page: s.pageNumber ?? 1,
        ),
  ];
  list.sort((a, b) => a.surahId.compareTo(b.surahId));
  return list;
}
