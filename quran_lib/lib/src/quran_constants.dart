/// Public constants of the Quran SDK.
abstract final class QuranConstants {
  /// King Fahd Mushaf 1441 print — standard black text.
  static const int versionKingFahd1441 = 1;

  /// King Fahd Mushaf 1441 print — colour-coded tajweed.
  static const int versionKingFahd1441Colored = 2;

  /// Warsh 'an Nafi', as the King Fahd Complex prints it.
  static const int versionWarsh = 3;

  /// Qalun 'an Nafi'.
  static const int versionQalun = 4;

  /// Shu'bah 'an 'Asim.
  static const int versionShubah = 5;

  /// Al-Duri 'an Abi 'Amr.
  static const int versionDuri = 6;

  /// Al-Susi 'an Abi 'Amr.
  static const int versionSusi = 7;

  /// Long-press highlights the whole aya.
  static const int highlightTypeAya = 1;

  /// Long-press highlights a single word.
  static const int highlightTypeWord = 2;

  /// Number of pages in the Mushaf.
  static const int totalPages = 604;

  /// Number of lines on every Mushaf page.
  static const int linesPerPage = 15;
}
