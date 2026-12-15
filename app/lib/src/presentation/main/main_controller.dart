import 'package:flutter/foundation.dart';
import 'package:quran_lib/quran_lib.dart';

import '../../util/color_utils.dart';
import '../quran/quran_reader_config.dart';

/// A list of colour choices with one selected (the Android `ColorModel` list).
class ColorChoices {
  ColorChoices(this.codes, {this.selected = 0});

  final List<String> codes;
  int selected;

  String get selectedCode => codes[selected];
}

/// State of the settings screen (the Android `MainViewModel`).
class MainController extends ChangeNotifier {
  final bgColors = ColorChoices(
      ['#FFFFFF', '#AF8F6E', '#0073C9', '#1BF802', '#FA050F', '#FDF8F2', '#000000', '#14352A']);
  final fontColors = ColorChoices(
      ['#000000', '#AF8F6E', '#0073C9', '#1BF802', '#FA050F', '#FDF8F2', '#FFFFFF', '#14352A']);
  final surahHeaderColors = ColorChoices(
      ['#000000', '#AF8F6E', '#0073C9', '#1BF802', '#FA050F', '#FDF8F2', '#FFFFFF', '#14352A']);
  final surahTitleColors = ColorChoices(
      ['#0073C9', '#AF8F6E', '#1BF802', '#FA050F', '#FDF8F2', '#FFFFFF', '#000000', '#14352A']);
  final ayaNumberColors = ColorChoices(
      ['#000000', '#AF8F6E', '#0073C9', '#1BF802', '#FA050F', '#FDF8F2', '#FFFFFF', '#14352A']);
  final highlightColors = ColorChoices(
      ['#550073C9', '#55AF8F6E', '#551BF802', '#55FA050F', '#55FDF8F2', '#55FFFF00', '#55000000', '#14352A']);
  final bookmarkHighlightColors = ColorChoices(
      ['#550073C9', '#55AF8F6E', '#551BF802', '#55FA050F', '#55FDF8F2', '#55FFFF00', '#55000000', '#14352A']);
  final errorHighlightColors = ColorChoices(
      ['#FFE53935', '#FFFF6D00', '#FF6200EE', '#FF018786', '#FF1565C0', '#FF2E7D32', '#FF000000', '#FFAF8F6E']);

  int pageToOpen = 1;
  int highlightType = QuranConstants.highlightTypeAya;
  bool isEnableJuzClick = false;
  bool isEnableSuraClick = false;
  bool isBoldFont = true;
  int quranPagesVersion = QuranConstants.versionKingFahd1441;

  void select(ColorChoices choices, int index) {
    choices.selected = index;
    notifyListeners();
  }

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  QuranReaderConfig buildConfig() => QuranReaderConfig(
        pageToOpen: pageToOpen,
        highlightType: highlightType,
        isEnableJuzClick: isEnableJuzClick,
        isEnableSuraClick: isEnableSuraClick,
        isBoldFont: isBoldFont,
        quranPagesVersion: quranPagesVersion,
        bgColor: parseHexColor(bgColors.selectedCode),
        fontColor: parseHexColor(fontColors.selectedCode),
        surahHeaderColor: parseHexColor(surahHeaderColors.selectedCode),
        surahTitleColor: parseHexColor(surahTitleColors.selectedCode),
        ayahNumberColor: parseHexColor(ayaNumberColors.selectedCode),
        highlightColor: parseHexColor(highlightColors.selectedCode),
        bookmarkHighlightColor: parseHexColor(bookmarkHighlightColors.selectedCode),
        errorHighlightColor: parseHexColor(errorHighlightColors.selectedCode),
      );
}
