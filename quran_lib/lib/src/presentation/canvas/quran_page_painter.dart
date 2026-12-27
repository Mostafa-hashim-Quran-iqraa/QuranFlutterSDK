import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/quran_models.dart';
import '../../quran_constants.dart';
import '../quran_aya_range.dart';
import '../quran_frames.dart';
import '../quran_pages_controller.dart';
import 'quran_page_cache.dart';
import 'quran_page_layout.dart';
import 'quran_page_layout.dart' as canvas_layout show baseTextSize;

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

/// The part of a surah's frame that is free for its name, in the narrowest of
/// the frames.
const _suraNameRoom = 0.34;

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
    this.baseTextSize = canvas_layout.baseTextSize,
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
    this.suraNameFontFamily = surahNameFontFamily,
    this.suraNamePackage = quranLibPackage,
    this.suraNameScale = 1.4,
    this.isSuraHeaderSilhouette = true,
    this.isTextFont = false,
  });

  final String fontFamily;

  /// The size of the text, at [baseTextSize] times the font scale.
  final double textSize;

  /// The size of the text at a font scale of 1: smaller inside a page border.
  final double baseTextSize;
  final Color fontColor;
  final Color highlightColor;
  final Color ayahNumberColor;
  /// Null for the frame's own colours.
  final Color? suraHeaderColor;
  final Color suraNameColor;
  final Color bookmarkHighlightColor;
  final Color errorHighlightColor;
  final bool isBold;
  final int highlightType;
  final double horizontalPadding;

  /// The surah's name: a ligature of the surah-name font for Hafs, text in the
  /// riwaya's font for the others.
  final String suraNameFontFamily;
  final String? suraNamePackage;

  /// Size of the surah's name in [baseTextSize]s.
  final double suraNameScale;

  /// All of the frame takes [suraHeaderColor].
  final bool isSuraHeaderSilhouette;

  /// One font of real text for all the pages, the riwayat's. Hafs has a font
  /// of drawings for each page, with the spaces inside its words.
  final bool isTextFont;

  /// The least gap between words at a font scale of 1.
  double get wordGap => isTextFont ? baseTextSize * textFontWordGap : wordGapPx;

  /// The least gap between words above it, in font sizes.
  double get minReflowGap => isTextFont ? textFontWordGap : defaultMinReflowGap;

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
      other.baseTextSize == baseTextSize &&
      other.suraNameFontFamily == suraNameFontFamily &&
      other.suraNamePackage == suraNamePackage &&
      other.suraNameScale == suraNameScale &&
      other.isSuraHeaderSilhouette == isSuraHeaderSilhouette &&
      other.isTextFont == isTextFont &&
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
        fontFamily, textSize, baseTextSize, fontColor, highlightColor, ayahNumberColor,
        suraHeaderColor, suraNameColor, bookmarkHighlightColor,
        errorHighlightColor, isBold, highlightType, horizontalPadding,
        suraNameFontFamily, suraNameScale, isSuraHeaderSilhouette, isTextFont);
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
    this.ranges = const [],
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

  /// Under the bookmarks and the selection.
  final List<QuranAyaRange> ranges;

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
      setEquals(other.bookmarkedAyaKeys, bookmarkedAyaKeys) &&
      listEquals(other.ranges, ranges);

  @override
  int get hashCode => Object.hash(selectedWord, selectedAyah, selectedSurah,
      ayaNumberToHighlight, surahIdToHighlight,
      bookmarkedAyaKeys.length, focusedWord, focusedWordColor, hiddenWords.length,
      errorWords.length, errorBackgroundColor, Object.hashAll(ranges));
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
  final middle = line.lineTop + line.lineHeight / 2;
  var room = width;
  if (image != null) {
    // No higher than its line, so that it never covers the words of the next.
    final fit = math.min(
      (width + style.horizontalPadding * 2) / image.width,
      line.lineHeight / image.height,
    );
    final halfWidth = image.width * fit / 2;
    final halfHeight = image.height * fit / 2;
    final dest = Rect.fromLTRB(
        width / 2 - halfWidth, middle - halfHeight, width / 2 + halfWidth, middle + halfHeight);
    final color = style.suraHeaderColor;
    if (style.isSuraHeaderSilhouette && color != null) {
      _drawTinted(canvas, image, dest, color);
    } else {
      _drawImage(canvas, image, dest, quranOrnamentFilter(color));
    }
    room = 2 * halfWidth * _suraNameRoom;
  }
  final painter = TextPainter(
    text: TextSpan(
      text: line.line.surahLigature,
      style: TextStyle(
        fontFamily: style.suraNameFontFamily,
        package: style.suraNamePackage,
        // The frame around it is as wide as the page at every font size.
        fontSize: style.baseTextSize * style.suraNameScale,
        color: style.suraNameColor,
      ),
    ),
    textDirection: TextDirection.rtl,
  )..layout();
  final fit = painter.width > 0 ? math.min(1.0, room / painter.width) : 1.0;
  canvas
    ..save()
    ..translate(width / 2, middle)
    ..scale(fit)
    ..translate(-width / 2, -middle);
  painter.paint(canvas, Offset(width / 2 - painter.width / 2, middle - painter.height / 2));
  canvas.restore();
  painter.dispose();
}

void _paintBasmala(
    Canvas canvas, LineLayout line, double width, QuranPageStyle style, ui.Image? image) {
  if (line.line.basmala case final text?) {
    // A riwaya writes it in its own way, with the page's font.
    TextPainter shape(TextStyle textStyle) => TextPainter(
          text: TextSpan(text: text, style: textStyle),
          textDirection: TextDirection.rtl,
        )..layout();
    final fill = shape(style.glyphStyle(style.fontColor));
    final stroke = style.isBold ? shape(style.glyphBoldStrokeStyle(style.fontColor)) : null;
    final ascent = fill.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final fit = fill.width > 0 ? math.min(1.0, width / fill.width) : 1.0;
    final offset = Offset((width - fill.width) / 2, line.baseline - ascent);
    canvas
      ..save()
      ..translate(width / 2, line.baseline)
      ..scale(fit)
      ..translate(-width / 2, -line.baseline);
    fill.paint(canvas, offset);
    stroke?.paint(canvas, offset);
    canvas.restore();
    fill.dispose();
    stroke?.dispose();
    return;
  }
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

void _drawImage(Canvas canvas, ui.Image image, Rect dest, ColorFilter? filter) {
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    dest,
    Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.medium
      ..colorFilter = filter,
  );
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

    // ── Ranges, such as a daily portion, under all the rest ─────────────
    for (final range in highlight.ranges) {
      fillSpan((w) => range.contains(w.surahId, w.ayah), range.color);
    }

    // ── Bookmarks (always visible) ──────────────────────────────────────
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
