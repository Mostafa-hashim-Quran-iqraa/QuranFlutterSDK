import 'json_utils.dart';

/// One aya as it appears in `quran.json`.
class AyaModel {
  const AyaModel({
    this.id,
    this.chapterId,
    this.sura,
    this.aya,
    this.page,
    this.lineStart,
    this.lineEnd,
    this.text,
    this.ayaText,
    this.surah,
  });

  /// Global aya id (1–6236).
  final int? id;

  /// Juz id this aya belongs to.
  final int? chapterId;

  /// Surah number (1–114).
  final int? sura;

  /// Aya number inside its surah.
  final int? aya;

  /// Mushaf page of the aya.
  final int? page;
  final int? lineStart;
  final int? lineEnd;

  /// Uthmani text with tashkeel (what is shown on the Mushaf page).
  final String? text;

  /// Simplified text without tashkeel (used for search).
  final String? ayaText;

  /// The surah this aya belongs to. Filled for search results.
  final SurahModel? surah;

  factory AyaModel.fromJson(Map<String, dynamic> json) => AyaModel(
        id: readInt(json['id']),
        chapterId: readInt(json['chapter_id']),
        sura: readInt(json['sura'] ?? json['surah_id']),
        aya: readInt(json['aya'] ?? json['number_in_surah']),
        page: readInt(json['page']),
        lineStart: readInt(json['line_start']),
        lineEnd: readInt(json['line_end']),
        text: readString(json['text']),
        ayaText: readString(json['aya_text']),
      );

  AyaModel copyWith({SurahModel? surah}) => AyaModel(
        id: id,
        chapterId: chapterId,
        sura: sura,
        aya: aya,
        page: page,
        lineStart: lineStart,
        lineEnd: lineEnd,
        text: text,
        ayaText: ayaText,
        surah: surah ?? this.surah,
      );
}

/// A Juz (part). In `quran.json` it is called a "chapter".
class ChapterModel {
  const ChapterModel({
    this.id,
    this.pageNumber,
    this.firstAyaId,
    this.name,
    this.nameAr,
    this.nameEn,
  });

  static const empty = ChapterModel();

  /// Juz number (1–30).
  final int? id;

  /// First page of this juz (or, inside a surah, the page where the surah
  /// enters this juz).
  final int? pageNumber;

  /// Global id of the aya that opens this juz.
  final int? firstAyaId;
  final String? name;
  final String? nameAr;
  final String? nameEn;

  factory ChapterModel.fromJson(Map<String, dynamic> json) => ChapterModel(
        id: readInt(json['id']),
        pageNumber: readInt(json['page_number']),
        firstAyaId: readInt(json['first_aya_id']),
        name: readString(json['name']),
        nameAr: readString(json['name_ar']),
        nameEn: readString(json['name_en']),
      );

  ChapterModel copyWith({int? pageNumber}) => ChapterModel(
        id: id,
        pageNumber: pageNumber ?? this.pageNumber,
        firstAyaId: firstAyaId,
        name: name,
        nameAr: nameAr,
        nameEn: nameEn,
      );
}

/// Surah names that `quran.json` spells without their hamza or madda.
const _surahNameFixes = {
  'ال عمران': 'آل عمران',
  'الانعام': 'الأنعام',
  'الاعراف': 'الأعراف',
  'الانفال': 'الأنفال',
  'ابراهيم': 'إبراهيم',
  'الاسراء': 'الإسراء',
  'الانبياء': 'الأنبياء',
  'الاحزاب': 'الأحزاب',
  'الاحقاف': 'الأحقاف',
  'الانسان': 'الإنسان',
  'النبا': 'النبأ',
  'الاعلى': 'الأعلى',
  'الاخلاص': 'الإخلاص',
};

/// [name] as it is written in the Mushaf, with its hamza or madda.
String? fixSurahName(String? name) => _surahNameFixes[name] ?? name;

/// A surah as it appears in `quran.json`.
class SurahModel {
  const SurahModel({
    this.id,
    this.chapterId,
    this.name,
    this.nameAr,
    this.nameEn,
    this.ligature = '',
    this.basmala,
    this.pageNumber,
    this.ayaNumbers,
    this.ayas = const [],
    this.chapters = const [],
  });

  static const empty = SurahModel();

  /// Surah number (1–114).
  final int? id;

  /// Juz in which the surah starts.
  final int? chapterId;
  final String? name;
  final String? nameAr;
  final String? nameEn;

  /// Ligature name rendered with the surah-name font (e.g. `surah002`). For a
  /// riwaya other than Hafs, the name as text in the riwaya's font.
  final String ligature;

  /// The basmala of a riwaya other than Hafs, as text in the riwaya's font.
  /// Null for Hafs, whose basmala is a picture, and for surah 9.
  final String? basmala;

  /// Page where the surah starts.
  final int? pageNumber;

  /// Number of ayas in the surah.
  final int? ayaNumbers;
  final List<AyaModel> ayas;

  /// The juz entries this surah spans.
  final List<ChapterModel> chapters;

  factory SurahModel.fromJson(Map<String, dynamic> json) {
    final nameAr = readString(json['name_ar']);
    return SurahModel(
      id: readInt(json['id']),
      chapterId: readInt(json['chapter_id']),
      name: readString(json['name']),
      nameAr: fixSurahName(nameAr),
      nameEn: readString(json['name_en']),
      ligature: readString(json['ligature']) ?? '',
      pageNumber: readInt(json['page_number'] ?? json['page']),
      ayaNumbers: readInt(json['aya_numbers'] ?? json['verses_count']),
      ayas: readList(json['ayas'], AyaModel.fromJson),
      chapters: readList(json['chapters'], ChapterModel.fromJson),
    );
  }
}

/// Root of `quran.json`.
class QuranFileResponseModel {
  const QuranFileResponseModel({this.suras = const [], this.chapters = const []});

  final List<SurahModel> suras;
  final List<ChapterModel> chapters;

  bool get isEmpty => suras.isEmpty;

  factory QuranFileResponseModel.fromJson(Map<String, dynamic> json) =>
      QuranFileResponseModel(
        suras: readList(json['suras'], SurahModel.fromJson),
        chapters: readList(json['chapters'], ChapterModel.fromJson),
      );
}

/// A row of the `pages_v4` table: one line of one Mushaf page.
class PageEntity {
  const PageEntity({
    required this.pageNumber,
    required this.lineNumber,
    this.lineType,
    this.isCentered,
    this.firstWordId,
    this.lastWordId,
    this.surahNumber,
    this.chapterNumber,
  });

  final int pageNumber;
  final int lineNumber;
  final String? lineType;
  final int? isCentered;
  final int? firstWordId;
  final int? lastWordId;
  final int? surahNumber;
  final int? chapterNumber;

  factory PageEntity.fromRow(Map<String, Object?> row) => PageEntity(
        pageNumber: readInt(row['page_number']) ?? 0,
        lineNumber: readInt(row['line_number']) ?? 0,
        lineType: readString(row['line_type']),
        isCentered: readInt(row['is_centered']),
        firstWordId: readInt(row['first_word_id']),
        lastWordId: readInt(row['last_word_id']),
        surahNumber: readInt(row['surah_number']),
        chapterNumber: readInt(row['chapter_number']),
      );
}

/// A row of the `words` table.
class WordEntity {
  const WordEntity({
    required this.id,
    this.location,
    this.surah,
    this.ayah,
    this.word,
    this.glyphV2,
    this.glyphV4,
    this.wordText,
  });

  final int id;
  final String? location;
  final int? surah;
  final int? ayah;
  final int? word;
  final String? glyphV2;
  final String? glyphV4;
  final String? wordText;

  factory WordEntity.fromRow(Map<String, Object?> row) => WordEntity(
        id: readInt(row['id']) ?? 0,
        location: readString(row['location']),
        surah: readInt(row['surah']),
        ayah: readInt(row['ayah']),
        word: readInt(row['word']),
        glyphV2: readString(row['glyph_v2']),
        glyphV4: readString(row['glyph_v4']),
        wordText: readString(row['word_text']),
      );
}

/// A word ready to be rendered on a page.
class WordModel {
  const WordModel({
    required this.id,
    required this.glyph,
    required this.wordText,
    required this.surahId,
    required this.surahName,
    required this.chapterId,
    required this.chapterName,
    required this.ayah,
    required this.word,
    this.location,
  });

  final int id;

  /// Glyph code drawn with the page font.
  final String glyph;

  /// Plain Arabic text of the word (with tashkeel).
  final String wordText;
  final int surahId;
  final String surahName;
  final int chapterId;
  final String chapterName;

  /// Aya number inside the surah.
  final int ayah;

  /// Word number inside the aya.
  final int word;

  /// `surah:ayah:word`, e.g. `2:5:3`.
  final String? location;

  /// True for the pseudo-word that draws the aya-end number.
  bool get isAyahNumber =>
      wordText.isNotEmpty &&
      wordText.runes.every((c) => c >= 0x0660 && c <= 0x0669);

  @override
  bool operator ==(Object other) =>
      other is WordModel && other.id == id && other.location == location;

  @override
  int get hashCode => Object.hash(id, location);

  @override
  String toString() => 'WordModel($location, $wordText)';
}

/// One line of a Mushaf page.
class LineModel {
  const LineModel({
    required this.lineNumber,
    required this.isCentered,
    required this.surahId,
    required this.surahName,
    required this.surahLigature,
    required this.chapterId,
    required this.chapterName,
    required this.lineType,
    required this.words,
    this.basmala,
  });

  static const lineTypeSurahName = 'surah_name';
  static const lineTypeBasmalah = 'basmallah';

  final int lineNumber;
  final bool isCentered;
  final int surahId;
  final String surahName;
  final String surahLigature;
  final int chapterId;
  final String chapterName;
  final String? lineType;
  final List<WordModel> words;

  /// On a basmala line of a riwaya other than Hafs: its text in the page font.
  /// Null when the basmala is the picture.
  final String? basmala;

  LineModel copyWith({List<WordModel>? words, bool? isCentered}) => LineModel(
        lineNumber: lineNumber,
        isCentered: isCentered ?? this.isCentered,
        surahId: surahId,
        surahName: surahName,
        surahLigature: surahLigature,
        chapterId: chapterId,
        chapterName: chapterName,
        lineType: lineType,
        words: words ?? this.words,
        basmala: basmala,
      );
}

/// A full Mushaf page.
class QuranPageModel {
  const QuranPageModel({
    required this.pageNumber,
    required this.lines,
    required this.surahModel,
    required this.chapterModel,
  });

  final int pageNumber;
  final List<LineModel> lines;

  /// Surah shown in the page header (the surah of the page's last line).
  final SurahModel surahModel;

  /// Juz shown in the page header (the juz of the page's last line).
  final ChapterModel chapterModel;
}

/// A surah entry inside a juz, for the Quran index screen.
class SurahIndexEntry {
  const SurahIndexEntry({
    required this.surahId,
    required this.surahNameAr,
    required this.firstAyaText,
    required this.page,
  });

  final int surahId;
  final String surahNameAr;

  /// Text (with tashkeel) of the first aya shown for this entry.
  final String firstAyaText;
  final int page;
}

/// A juz with the surahs that appear in it.
class JuzIndexItem {
  const JuzIndexItem({
    required this.juzId,
    required this.juzNameAr,
    required this.surahs,
  });

  final int juzId;
  final String juzNameAr;
  final List<SurahIndexEntry> surahs;
}

/// A quarter of a hizb (rub), where a ۞ is printed unless a surah starts there.
class QuarterIndexItem {
  const QuarterIndexItem({
    required this.number,
    required this.surahId,
    required this.surahNameAr,
    required this.aya,
    required this.page,
    required this.firstAyaText,
  });

  /// 1–240 in the whole Mushaf.
  final int number;

  /// The surah and the aya (number inside it) the quarter starts with.
  final int surahId;
  final String surahNameAr;
  final int aya;
  final int page;

  /// Text (with tashkeel) of that aya, without the ۞.
  final String firstAyaText;

  /// 1–30.
  int get juzId => (number - 1) ~/ 8 + 1;

  /// 1–60.
  int get hizbId => (number - 1) ~/ 4 + 1;

  /// 1–8.
  int get numberInJuz => (number - 1) % 8 + 1;

  /// 1–4.
  int get numberInHizb => (number - 1) % 4 + 1;
}

/// A lightweight surah entry for the surah list.
class SurahListItem {
  const SurahListItem({
    required this.surahId,
    required this.surahNameAr,
    required this.ayaCount,
    required this.page,
  });

  final int surahId;
  final String surahNameAr;
  final int ayaCount;
  final int page;
}
