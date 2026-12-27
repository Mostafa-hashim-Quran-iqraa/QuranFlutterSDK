import 'package:sqlite3/sqlite3.dart';

import '../models/json_utils.dart';
import '../models/quran_models.dart';
import 'quran_quarters.dart';
import 'quran_riwaya.dart';

/// Synchronous read-only access to the downloaded `quran.db`.
///
/// Every method opens and closes the database, so it is safe to call from a
/// background isolate.
abstract final class QuranDatabase {
  static List<PageEntity> readPages(String dbPath, [Riwaya? riwaya]) => _use(
        dbPath,
        (db) => _rows(db, 'SELECT * FROM ${pagesTable(riwaya)}', PageEntity.fromRow),
      );

  static List<WordEntity> readWords(String dbPath, [Riwaya? riwaya]) =>
      _use(dbPath, (db) => _readWords(db, riwaya));

  /// The table of the lines of the pages: `pages_v4` for Hafs.
  static String pagesTable(Riwaya? riwaya) =>
      riwaya == null ? 'pages_v4' : 'pages_${riwaya.key}';

  /// The surahs with their ayas, and the juzs: what `quran.json` has for Hafs.
  static QuranFileResponseModel readRiwaya(String dbPath, Riwaya riwaya) =>
      _use(dbPath, (db) => readRiwayaFrom(db, riwaya));

  static List<QuarterStart> readRiwayaQuarters(String dbPath, Riwaya riwaya) => _use(
        dbPath,
        (db) => _rows(
          db,
          'SELECT sura, aya, page FROM quarters_${riwaya.key} ORDER BY id',
          (row) => QuarterStart(
            readInt(row['sura']) ?? 0,
            readInt(row['aya']) ?? 0,
            page: readInt(row['page']),
          ),
        ),
      );

  /// True when the file opens and has [table].
  static bool hasTable(String dbPath, String table) {
    try {
      return _use(
        dbPath,
        (db) => db.select(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
          [table],
        ).isNotEmpty,
      );
    } on Object {
      return false;
    }
  }

  static QuranFileResponseModel readRiwayaFrom(Database db, Riwaya riwaya) {
    final key = riwaya.key;
    final chapters = _rows(
      db,
      'SELECT id, name_ar, name_en, page_number, first_aya_id FROM chapters_$key ORDER BY id',
      ChapterModel.fromJson,
    );
    final ayasBySurah = <int, List<AyaModel>>{};
    for (final aya in _rows(
      db,
      'SELECT id, sura, aya, chapter_id, page, line_start, line_end, text, aya_text '
      'FROM ayas_$key ORDER BY id',
      AyaModel.fromJson,
    )) {
      ayasBySurah.putIfAbsent(aya.sura ?? 0, () => []).add(aya);
    }
    final suras = _rows(
      db,
      'SELECT id, name_ar, name_en, aya_numbers, page_number, ligature, basmala '
      'FROM suras_$key ORDER BY id',
      (row) {
        final id = readInt(row['id']);
        final ayas = ayasBySurah[id] ?? const <AyaModel>[];
        return SurahModel(
          id: id,
          nameAr: fixSurahName(readString(row['name_ar'])),
          nameEn: readString(row['name_en']),
          ayaNumbers: readInt(row['aya_numbers']),
          pageNumber: readInt(row['page_number']),
          ligature: readString(row['ligature']) ?? '',
          basmala: readString(row['basmala']),
          chapterId: ayas.firstOrNull?.chapterId,
          ayas: ayas,
          chapters: chaptersOf(ayas, chapters),
        );
      },
    );
    return QuranFileResponseModel(suras: suras, chapters: chapters);
  }

  static List<WordEntity> _readWords(Database db, Riwaya? riwaya) {
    if (riwaya == null) return _rows(db, 'SELECT * FROM words', WordEntity.fromRow);
    // The view words_<riwaya> is far slower than the table under it.
    return _rows(
      db,
      'SELECT id, surah, ayah, word, glyph FROM glyphs_${riwaya.key} ORDER BY id',
      (row) {
        final surah = readInt(row['surah']) ?? 0;
        final ayah = readInt(row['ayah']) ?? 0;
        final word = readInt(row['word']) ?? 0;
        final glyph = readString(row['glyph']) ?? '';
        return WordEntity(
          id: readInt(row['id']) ?? 0,
          location: '$surah:$ayah:$word',
          surah: surah,
          ayah: ayah,
          word: word,
          glyphV2: glyph,
          glyphV4: glyph,
          wordText: riwayaWordText(glyph, ayah),
        );
      },
    );
  }

  /// Everything a riwaya's pages are built from, in one opening of the file.
  static ({
    QuranFileResponseModel data,
    List<PageEntity> pages,
    List<WordEntity> words,
  }) readRiwayaPages(String dbPath, Riwaya riwaya) => _use(dbPath, (db) => (
        data: readRiwayaFrom(db, riwaya),
        pages: _rows(db, 'SELECT * FROM ${pagesTable(riwaya)}', PageEntity.fromRow),
        words: _readWords(db, riwaya),
      ));

  static T _use<T>(String dbPath, T Function(Database db) read) {
    final db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
    try {
      return read(db);
    } finally {
      db.close();
    }
  }

  static List<T> _rows<T>(
    Database db,
    String sql,
    T Function(Map<String, dynamic> row) map,
  ) =>
      [for (final row in db.select(sql)) map(Map<String, dynamic>.of(row))];
}

/// The juzs a surah is in, each with the page where the surah's part of it
/// starts.
List<ChapterModel> chaptersOf(List<AyaModel> ayas, List<ChapterModel> chapters) {
  final firstPage = <int, int?>{};
  for (final aya in ayas) {
    firstPage.putIfAbsent(aya.chapterId ?? 0, () => aya.page);
  }
  return [
    for (final MapEntry(key: id, value: page) in firstPage.entries)
      if (chapters.where((c) => c.id == id).firstOrNull case final chapter?)
        chapter.copyWith(pageNumber: page),
  ];
}

/// The font draws the number of aya 1 here, that of aya 2 on the next one,
/// and so on.
const _firstAyaMark = 0xFC00;

/// The word as text to copy and share, from what the riwaya font is given.
String riwayaWordText(String glyph, int ayah) {
  if (glyph == String.fromCharCode(_firstAyaMark + ayah - 1)) {
    return String.fromCharCodes(ayah.toString().codeUnits.map((c) => 0x0660 + c - 0x30));
  }
  // Drawing needs the variation selectors; the ۞ is a word of its own.
  return glyph.replaceAll('\uFE00', '').replaceAll('۞', '۞ ');
}
