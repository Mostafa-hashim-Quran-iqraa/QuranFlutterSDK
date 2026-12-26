import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/quran_models.dart';
import '../../quran_constants.dart';
import '../quran_pages_controller.dart';
import 'quran_page_cache.dart';
import 'quran_page_layout.dart';

/// Stroke used to fake a bold weight for the Mushaf glyph fonts, which have
/// no bold variant. The width grows with the text so it looks the same on
/// every screen.
Paint quranBoldStrokePaint(Color color, double fontSize) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = fontSize * 0.035
  ..strokeJoin = StrokeJoin.round
  ..color = color;

/// The parts of [word] that are drawn apart, right to left, [quranPartGap] font
/// sizes from each other. Only the ۞ is apart from the word after it: the page
/// fonts kern it like a pause mark, which pulls it over the letters.
List<String> quranGlyphParts(WordModel word) {
  final glyph = word.glyph;
  return word.wordText.startsWith('۞') && glyph.length > 1
      ? [glyph[0], glyph.substring(1)]
      : [glyph];
}

const quranPartGap = 0.14;

/// A word laid out in its page font and colour.
class QuranShapedWord {
  QuranShapedWord(WordModel word, QuranPageStyle style, {bool isError = false})
      : _gap = quranPartGap * style.textSize {
    final color = word.isAyahNumber
        ? style.ayahNumberColor
        : isError
            ? style.errorHighlightColor
            : style.fontColor;
    TextPainter shape(String part, TextStyle style) => TextPainter(
          text: TextSpan(text: part, style: style),
          textDirection: TextDirection.rtl,
        )..layout();
    var width = -_gap;
    for (final part in quranGlyphParts(word)) {
      final fill = shape(part, style.glyphStyle(color));
      _parts.add((
        width: fill.width,
        ascent: fill.computeDistanceToActualBaseline(TextBaseline.alphabetic),
        fill: fill,
        stroke: style.isBold ? shape(part, style.glyphBoldStrokeStyle(color)) : null,
      ));
      width += _gap + fill.width;
    }
    this.width = width;
  }

  final double _gap;
  final _parts = <({double width, double ascent, TextPainter fill, TextPainter? stroke})>[];
  late final double width;

  void paint(Canvas canvas, {required double right, required double baseline}) {
    var x = right;
    for (final part in _parts) {
      x -= part.width;
      final offset = Offset(x, baseline - part.ascent);
      part.fill.paint(canvas, offset);
      part.stroke?.paint(canvas, offset);
      x -= _gap;
    }
  }

  void dispose() {
    for (final part in _parts) {
      part.fill.dispose();
      part.stroke?.dispose();
    }
  }
}

/// Colours and options used to draw a page.
@immutable
class QuranPageStyle {
  const QuranPageStyle({
    required this.fontFamily,
    required this.textSize,
    required this.fontColor,
    required this.highlightColor,
    required this.ayahNumberColor,
    required this.suraHeaderColor,
    required this.suraNameColor,
    required this.bookmarkHighlightColor,
    required this.errorHighlightColor,
    required this.isBold,
    required this.highlightType,
    required this.horizontalPadding,
  });

  final String fontFamily;
  final double textSize;
  final Color fontColor;
  final Color highlightColor;
  final Color ayahNumberColor;
  final Color suraHeaderColor;
  final Color suraNameColor;
  final Color bookmarkHighlightColor;
  final Color errorHighlightColor;
  final bool isBold;
  final int highlightType;
  final double horizontalPadding;

  TextStyle glyphStyle(Color color) => TextStyle(
        fontFamily: fontFamily,
        fontSize: textSize,
        color: color,
        height: 1,
      );

  /// Outline drawn over [glyphStyle] when [isBold]: thickens every stroke
  /// evenly, without the offset "double" look a shadow gives.
  TextStyle glyphBoldStrokeStyle(Color color) => TextStyle(
        fontFamily: fontFamily,
        fontSize: textSize,
        height: 1,
        foreground: quranBoldStrokePaint(color, textSize),
      );

  @override
  bool operator ==(Object other) =>
      other is QuranPageStyle &&
      other.fontFamily == fontFamily &&
      other.textSize == textSize &&
      other.fontColor == fontColor &&
      other.highlightColor == highlightColor &&
      other.ayahNumberColor == ayahNumberColor &&
      other.suraHeaderColor == suraHeaderColor &&
      other.suraNameColor == suraNameColor &&
      other.bookmarkHighlightColor == bookmarkHighlightColor &&
      other.errorHighlightColor == errorHighlightColor &&
      other.isBold == isBold &&
      other.highlightType == highlightType &&
      other.horizontalPadding == horizontalPadding;

  @override
  int get hashCode => Object.hash(
        fontFamily, textSize, fontColor, highlightColor, ayahNumberColor,
        suraHeaderColor, suraNameColor, bookmarkHighlightColor,
        errorHighlightColor, isBold, highlightType, horizontalPadding);
}

/// What is highlighted on the page.
@immutable
class QuranPageHighlight {
  const QuranPageHighlight({
    this.selectedWord,
    this.selectedAyah,
    this.selectedSurah,
    this.ayaNumberToHighlight = -1,
    this.surahIdToHighlight = -1,
    this.bookmarkedAyaKeys = const {},
    this.focusedWord,
    this.focusedWordColor,
    this.hiddenWords = const {},
    this.errorWords = const {},
    this.errorBackgroundColor,
  });

  final WordModel? selectedWord;
  final int? selectedAyah;
  final int? selectedSurah;

  /// External highlight (search result / bookmark navigation).
  final int ayaNumberToHighlight;
  final int surahIdToHighlight;

  /// `surahId * 10000 + ayah` of every bookmarked aya.
  final Set<int> bookmarkedAyaKeys;

  /// The location of the word over [focusedWordColor].
  final String? focusedWord;
  final Color? focusedWordColor;

  /// Locations of the words that are not drawn. Their places stay empty.
  final Set<String> hiddenWords;

  /// Locations of the words over [errorBackgroundColor].
  final Set<String> errorWords;
  final Color? errorBackgroundColor;

  static int ayaKey(int surahId, int ayah) => surahId * 10000 + ayah;

  @override
  bool operator ==(Object other) =>
      other is QuranPageHighlight &&
      other.selectedWord == selectedWord &&
      other.selectedAyah == selectedAyah &&
      other.selectedSurah == selectedSurah &&
      other.ayaNumberToHighlight == ayaNumberToHighlight &&
      other.surahIdToHighlight == surahIdToHighlight &&
      other.focusedWord == focusedWord &&
      other.focusedWordColor == focusedWordColor &&
      setEquals(other.hiddenWords, hiddenWords) &&
      setEquals(other.errorWords, errorWords) &&
      other.errorBackgroundColor == errorBackgroundColor &&
      setEquals(other.bookmarkedAyaKeys, bookmarkedAyaKeys);

  @override
  int get hashCode => Object.hash(selectedWord, selectedAyah, selectedSurah,
      ayaNumberToHighlight, surahIdToHighlight,
      bookmarkedAyaKeys.length, focusedWord, focusedWordColor, hiddenWords.length,
      errorWords.length, errorBackgroundColor);
}

/// The images of the surah header and the basmala, tinted when drawn.
@immutable
class QuranPageImages {
  const QuranPageImages({this.suraHeader, this.basmala});

  final ui.Image? suraHeader;
  final ui.Image? basmala;

  @override
  bool operator ==(Object other) =>
      other is QuranPageImages &&
      other.suraHeader == suraHeader &&
      other.basmala == basmala;

  @override
  int get hashCode => Object.hash(suraHeader, basmala);
}

/// Draws [line] without its highlights and the words of [hidden].
void paintQuranLine(
  Canvas canvas,
  LineLayout line,
  double width,
  QuranPageStyle style,
  QuranPageImages images,
  Map<WordModel, QuranShapedWord> shaped, {
  Set<String> hidden = const {},
}) {
  switch (line.line.lineType) {
    case LineModel.lineTypeSurahName:
      _paintSurahHeader(canvas, line, width, style, images.suraHeader);
    case LineModel.lineTypeBasmalah:
      _paintBasmala(canvas, line, width, style, images.basmala);
    default:
      canvas.save();
      _squeeze(canvas, line, width);
      for (final (i, word) in line.line.words.indexed) {
        if (hidden.contains(word.location)) continue;
        shaped[word]!.paint(canvas,
            right: line.wordX[i] + line.wordWidths[i], baseline: line.baseline);
      }
      canvas.restore();
  }
}

/// Squeezes a line that is wider than the page around its right edge.
void _squeeze(Canvas canvas, LineLayout line, double width) {
  if (line.scaleX >= 1) return;
  canvas
    ..translate(width, 0)
    ..scale(line.scaleX, 1)
    ..translate(-width, 0);
}

void _paintSurahHeader(
    Canvas canvas, LineLayout line, double width, QuranPageStyle style, ui.Image? image) {
  Rect dest;
  if (image != null) {
    final ratio = image.width / image.height;
    final drawW = width + style.horizontalPadding * 2;
    final drawH = drawW / ratio;
    final top = line.lineTop + (line.lineHeight - drawH) / 2;
    dest = Rect.fromLTWH(-style.horizontalPadding, top, drawW, drawH);
    _drawTinted(canvas, image, dest, style.suraHeaderColor);
  } else {
    dest = Rect.fromLTWH(0, line.lineTop, width, line.lineHeight);
  }
  final painter = TextPainter(
    text: TextSpan(
      text: line.line.surahLigature,
      style: TextStyle(
        fontFamily: surahNameFontFamily,
        package: quranLibPackage,
        // The frame around it is as wide as the page at every font size.
        fontSize: baseTextSize * 1.4,
        color: style.suraNameColor,
      ),
    ),
    textDirection: TextDirection.rtl,
  )..layout();
  painter.paint(
    canvas,
    Offset(width / 2 - painter.width / 2, dest.center.dy - painter.height / 2),
  );
  painter.dispose();
}

void _paintBasmala(
    Canvas canvas, LineLayout line, double width, QuranPageStyle style, ui.Image? image) {
  if (image == null) return;
  final ratio = image.width / image.height;
  final drawH = line.lineHeight * 0.85;
  final drawW = (drawH * ratio).clamp(0.0, width * 0.8);
  final finalH = drawW / ratio;
  final dest = Rect.fromLTWH(
    (width - drawW) / 2,
    line.lineTop + (line.lineHeight - finalH) / 2,
    drawW,
    finalH,
  );
  _drawTinted(canvas, image, dest, style.fontColor);
}

void _drawTinted(Canvas canvas, ui.Image image, Rect dest, Color color) {
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    dest,
    Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.mode(color, BlendMode.srcIn),
  );
}

/// Draws one prepared Mushaf page over its highlights.
class QuranPagePainter extends CustomPainter {
  QuranPagePainter({
    required this.page,
    required this.layout,
    required this.highlight,
  }) : super(repaint: page);

  final QuranPreparedPage page;
  final QuranPageLayout layout;
  final QuranPageHighlight highlight;

  QuranPageStyle get style => page.style;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..style = PaintingStyle.fill;
    for (final line in layout.lines) {
      _paintHighlights(canvas, line, size.width, fill);
    }
    page.paint(canvas, hidden: highlight.hiddenWords);
  }

  void _paintHighlights(Canvas canvas, LineLayout line, double width, Paint fill) {
    final words = line.line.words;
    if (words.isEmpty) return;
    final top = line.lineTop;
    final bottom = line.lineTop + line.lineHeight;

    canvas.save();
    _squeeze(canvas, line, width);

    void fillSpan(bool Function(WordModel) test, Color color) {
      double? left;
      double? right;
      for (var i = 0; i < words.length; i++) {
        if (!test(words[i])) continue;
        final l = line.wordX[i];
        final r = l + line.wordWidths[i];
        left = left == null || l < left ? l : left;
        right = right == null || r > right ? r : right;
      }
      if (left != null && right != null) {
        canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), fill..color = color);
      }
    }

    // ── Bookmarks (always visible, drawn first) ─────────────────────────
    if (highlight.bookmarkedAyaKeys.isNotEmpty) {
      final keys = <int>{
        for (final w in words)
          if (highlight.bookmarkedAyaKeys
              .contains(QuranPageHighlight.ayaKey(w.surahId, w.ayah)))
            QuranPageHighlight.ayaKey(w.surahId, w.ayah),
      };
      for (final key in keys) {
        fillSpan((w) => QuranPageHighlight.ayaKey(w.surahId, w.ayah) == key,
            style.bookmarkHighlightColor);
      }
    }

    // ── Words with a mistake ────────────────────────────────────────────
    if (highlight.errorBackgroundColor case final color?) {
      for (final word in words) {
        if (highlight.errorWords.contains(word.location) &&
            !highlight.hiddenWords.contains(word.location)) {
          fillSpan((w) => w == word, color);
        }
      }
    }

    // ── Selection / external highlight ──────────────────────────────────
    if (highlight.ayaNumberToHighlight != -1 && highlight.surahIdToHighlight != -1) {
      fillSpan(
        (w) =>
            w.ayah == highlight.ayaNumberToHighlight &&
            w.surahId == highlight.surahIdToHighlight,
        style.highlightColor,
      );
    } else if (style.highlightType == QuranConstants.highlightTypeAya) {
      if (highlight.selectedAyah != null && highlight.selectedSurah != null) {
        fillSpan(
          (w) =>
              w.ayah == highlight.selectedAyah &&
              w.surahId == highlight.selectedSurah,
          style.highlightColor,
        );
      }
    } else if (highlight.selectedWord != null) {
      for (var i = 0; i < words.length; i++) {
        if (words[i].location == highlight.selectedWord!.location) {
          canvas.drawRect(
            Rect.fromLTRB(line.wordX[i], top, line.wordX[i] + line.wordWidths[i], bottom),
            fill..color = style.highlightColor,
          );
        }
      }
    }

    // ── The focused word, over the others ───────────────────────────────
    if ((highlight.focusedWord, highlight.focusedWordColor)
        case (final focused?, final color?)) {
      fillSpan((w) => w.location == focused, color);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(QuranPagePainter old) =>
      !identical(old.page, page) ||
      !identical(old.layout, layout) ||
      old.highlight != highlight;
}
