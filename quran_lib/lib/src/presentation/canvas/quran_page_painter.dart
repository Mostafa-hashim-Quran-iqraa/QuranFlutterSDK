import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/quran_models.dart';
import '../../quran_constants.dart';
import '../quran_pages_controller.dart';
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

/// Width of [word] in [style].
double measureQuranWord(WordModel word, TextStyle style) {
  final parts = quranGlyphParts(word);
  var width = (parts.length - 1) * quranPartGap * style.fontSize!;
  for (final part in parts) {
    final painter = TextPainter(
      text: TextSpan(text: part, style: style),
      textDirection: TextDirection.rtl,
    )..layout();
    width += painter.width;
    painter.dispose();
  }
  return width;
}

void _paintQuranWord(
  Canvas canvas,
  WordModel word,
  TextStyle style, {
  required double right,
  required double baseline,
}) {
  var x = right;
  for (final part in quranGlyphParts(word)) {
    final painter = TextPainter(
      text: TextSpan(text: part, style: style),
      textDirection: TextDirection.rtl,
    )..layout();
    x -= painter.width;
    final ascent = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.paint(canvas, Offset(x, baseline - ascent));
    painter.dispose();
    x -= quranPartGap * style.fontSize!;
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
    this.errorWordLocations = const {},
  });

  final WordModel? selectedWord;
  final int? selectedAyah;
  final int? selectedSurah;

  /// External highlight (search result / bookmark navigation).
  final int ayaNumberToHighlight;
  final int surahIdToHighlight;

  /// `surahId * 10000 + ayah` of every bookmarked aya.
  final Set<int> bookmarkedAyaKeys;
  final Set<String> errorWordLocations;

  static int ayaKey(int surahId, int ayah) => surahId * 10000 + ayah;

  @override
  bool operator ==(Object other) =>
      other is QuranPageHighlight &&
      other.selectedWord == selectedWord &&
      other.selectedAyah == selectedAyah &&
      other.selectedSurah == selectedSurah &&
      other.ayaNumberToHighlight == ayaNumberToHighlight &&
      other.surahIdToHighlight == surahIdToHighlight &&
      setEquals(other.bookmarkedAyaKeys, bookmarkedAyaKeys) &&
      setEquals(other.errorWordLocations, errorWordLocations);

  @override
  int get hashCode => Object.hash(selectedWord, selectedAyah, selectedSurah,
      ayaNumberToHighlight, surahIdToHighlight,
      bookmarkedAyaKeys.length, errorWordLocations.length);
}

/// Draws one Mushaf page from a precomputed [QuranPageLayout].
class QuranPagePainter extends CustomPainter {
  QuranPagePainter({
    required this.layout,
    required this.style,
    required this.highlight,
    required this.suraHeaderImage,
    required this.basmalaImage,
  });

  final QuranPageLayout layout;
  final QuranPageStyle style;
  final QuranPageHighlight highlight;
  final ui.Image? suraHeaderImage;
  final ui.Image? basmalaImage;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final fill = Paint()..style = PaintingStyle.fill;

    for (final line in layout.lines) {
      switch (line.line.lineType) {
        case LineModel.lineTypeSurahName:
          _paintSurahHeader(canvas, line, width);
        case LineModel.lineTypeBasmalah:
          _paintBasmala(canvas, line, width);
        default:
          _paintWords(canvas, line, width, fill);
      }
    }
  }

  void _paintSurahHeader(Canvas canvas, LineLayout line, double width) {
    final image = suraHeaderImage;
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

  void _paintBasmala(Canvas canvas, LineLayout line, double width) {
    final image = basmalaImage;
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

  void _paintWords(Canvas canvas, LineLayout line, double width, Paint fill) {
    final words = line.line.words;
    if (words.isEmpty) return;
    final top = line.lineTop;
    final bottom = line.lineTop + line.lineHeight;

    canvas.save();
    if (line.scaleX < 1) {
      canvas
        ..translate(width, line.baseline)
        ..scale(line.scaleX, 1)
        ..translate(-width, -line.baseline);
    }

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

    // ── Glyphs ──────────────────────────────────────────────────────────
    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      final isError = highlight.errorWordLocations.isNotEmpty &&
          highlight.errorWordLocations.contains(word.location);
      final color = word.isAyahNumber
          ? style.ayahNumberColor
          : isError
              ? style.errorHighlightColor
              : style.fontColor;
      void paint(TextStyle style) => _paintQuranWord(canvas, word, style,
          right: line.wordX[i] + line.wordWidths[i], baseline: line.baseline);
      paint(style.glyphStyle(color));
      if (style.isBold) paint(style.glyphBoldStrokeStyle(color));
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(QuranPagePainter old) =>
      !identical(old.layout, layout) ||
      old.style != style ||
      old.highlight != highlight ||
      old.suraHeaderImage != suraHeaderImage ||
      old.basmalaImage != basmalaImage;
}
