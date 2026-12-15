/// A bookmarked aya.
class BookmarkModel {
  BookmarkModel({
    required this.surahId,
    required this.ayah,
    required this.page,
    required this.surahName,
    required this.ayaText,
    int? savedAt,
  }) : savedAt = savedAt ?? DateTime.now().millisecondsSinceEpoch;

  final int surahId;
  final int ayah;
  final int page;
  final String surahName;
  final String ayaText;

  /// Epoch ms when it was saved.
  final int savedAt;

  factory BookmarkModel.fromJson(Map<String, dynamic> json) => BookmarkModel(
        surahId: json['surahId'] as int,
        ayah: json['ayah'] as int,
        page: json['page'] as int,
        surahName: json['surahName'] as String,
        ayaText: json['ayaText'] as String,
        savedAt: json['savedAt'] as int?,
      );

  Map<String, dynamic> toJson() => {
        'surahId': surahId,
        'ayah': ayah,
        'page': page,
        'surahName': surahName,
        'ayaText': ayaText,
        'savedAt': savedAt,
      };
}

/// A word flagged as a memorisation error.
class WordErrorModel {
  WordErrorModel({
    required this.location,
    required this.wordText,
    required this.surahId,
    required this.surahName,
    required this.ayah,
    required this.page,
    int? savedAt,
  }) : savedAt = savedAt ?? DateTime.now().millisecondsSinceEpoch;

  /// `surah:ayah:word` — matches `WordModel.location`.
  final String location;
  final String wordText;
  final int surahId;
  final String surahName;
  final int ayah;
  final int page;
  final int savedAt;

  factory WordErrorModel.fromJson(Map<String, dynamic> json) => WordErrorModel(
        location: json['location'] as String,
        wordText: json['wordText'] as String,
        surahId: json['surahId'] as int,
        surahName: json['surahName'] as String,
        ayah: json['ayah'] as int,
        page: json['page'] as int,
        savedAt: json['savedAt'] as int?,
      );

  Map<String, dynamic> toJson() => {
        'location': location,
        'wordText': wordText,
        'surahId': surahId,
        'surahName': surahName,
        'ayah': ayah,
        'page': page,
        'savedAt': savedAt,
      };
}
