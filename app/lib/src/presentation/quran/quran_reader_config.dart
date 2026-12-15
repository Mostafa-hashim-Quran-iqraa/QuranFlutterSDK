import 'dart:ui';

import 'package:quran_lib/quran_lib.dart';

/// Everything the settings screen passes to the Quran / bookmarks screens
/// (the Android intent extras).
class QuranReaderConfig {
  const QuranReaderConfig({
    this.pageToOpen = 1,
    this.highlightType = QuranConstants.highlightTypeAya,
    this.isEnableJuzClick = false,
    this.isEnableSuraClick = false,
    this.isBoldFont = true,
    this.quranPagesVersion = QuranConstants.versionKingFahd1441,
    this.bgColor = const Color(0xFFFDF8F2),
    this.fontColor = const Color(0xFF000000),
    this.surahHeaderColor = const Color(0xFF000000),
    this.surahTitleColor = const Color(0xFF000000),
    this.highlightColor = const Color(0xFFDBEBF7),
    this.bookmarkHighlightColor = QuranColors.bookmarkHighlight,
    this.errorHighlightColor = QuranColors.errorHighlight,
    this.ayahNumberColor = const Color(0xFF000000),
    this.ayaNumberInSuraToHighlight = -1,
    this.surahIdToHighlight = -1,
  });

  final int pageToOpen;
  final int highlightType;
  final bool isEnableJuzClick;
  final bool isEnableSuraClick;
  final bool isBoldFont;
  final int quranPagesVersion;
  final Color bgColor;
  final Color fontColor;
  final Color surahHeaderColor;
  final Color surahTitleColor;
  final Color highlightColor;
  final Color bookmarkHighlightColor;
  final Color errorHighlightColor;
  final Color ayahNumberColor;

  /// Aya to highlight when the page opens (bookmark / search navigation).
  final int ayaNumberInSuraToHighlight;
  final int surahIdToHighlight;

  QuranReaderConfig copyWith({
    int? pageToOpen,
    int? ayaNumberInSuraToHighlight,
    int? surahIdToHighlight,
  }) =>
      QuranReaderConfig(
        pageToOpen: pageToOpen ?? this.pageToOpen,
        highlightType: highlightType,
        isEnableJuzClick: isEnableJuzClick,
        isEnableSuraClick: isEnableSuraClick,
        isBoldFont: isBoldFont,
        quranPagesVersion: quranPagesVersion,
        bgColor: bgColor,
        fontColor: fontColor,
        surahHeaderColor: surahHeaderColor,
        surahTitleColor: surahTitleColor,
        highlightColor: highlightColor,
        bookmarkHighlightColor: bookmarkHighlightColor,
        errorHighlightColor: errorHighlightColor,
        ayahNumberColor: ayahNumberColor,
        ayaNumberInSuraToHighlight:
            ayaNumberInSuraToHighlight ?? this.ayaNumberInSuraToHighlight,
        surahIdToHighlight: surahIdToHighlight ?? this.surahIdToHighlight,
      );
}
