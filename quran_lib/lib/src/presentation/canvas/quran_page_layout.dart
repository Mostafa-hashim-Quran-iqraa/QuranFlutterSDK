import 'dart:math' as math;
import 'dart:ui';

import '../../models/quran_models.dart';
import '../../quran_constants.dart';

/// Gap kept between words, in logical pixels. The fonts of the Hafs pages
/// have their spaces inside the words.
const wordGapPx = 1.0;

/// The same for a font without them (the riwayat), in font sizes. It is also
/// their least gap on a reflowed line.
const textFontWordGap = 0.2;

/// Size of the Mushaf text at a font scale of 1, in logical pixels.
const baseTextSize = 20.0;

/// Measures the advance width of a word with the page font at [baseTextSize].
typedef GlyphMeasurer = double Function(WordModel word);

/// Where every word of a page goes. Computed once per page/size and shared by
/// the painter and the hit-testing.
class QuranPageLayout {
  QuranPageLayout._(this.size, this.lines, this.hitRects);

  final Size size;
  final List<LineLayout> lines;

  /// Word → tap area, in widget coordinates (scale already applied).
  final List<(WordModel, Rect)> hitRects;

  /// The word under [position], or the nearest one of its line when it is
  /// between two words.
  WordModel? wordAt(Offset position) {
    final (x, y) = (position.dx, position.dy);
    WordModel? nearest;
    var distance = double.infinity;
    var left = double.infinity;
    var right = double.negativeInfinity;
    for (final (word, rect) in hitRects) {
      if (y < rect.top || y >= rect.bottom) continue;
      left = math.min(left, rect.left);
      right = math.max(right, rect.right);
      final d = math.max(0.0, math.max(rect.left - x, x - rect.right));
      if (d < distance) {
        distance = d;
        nearest = word;
      }
    }
    return x >= left && x < right ? nearest : null;
  }

  /// The tap area of [word], in widget coordinates.
  Rect? rectOf(WordModel word) {
    for (final (w, rect) in hitRects) {
      if (w == word) return rect;
    }
    return null;
  }

  /// Lays out [page] on a canvas of [size]. The 15 Mushaf lines share the
  /// height evenly; a page with fewer lines is centred vertically.
  ///
  /// With a [fontScale] above 1 the Mushaf lines no longer fit: the same words
  /// flow, in order, into as many lines as they need, and the resulting
  /// [QuranPageLayout.size] can be taller than [size].
  ///
  /// [measure] gives a word's width at [textSize], the size of the text at a
  /// scale of 1. [wordGap] is the least gap between words at that scale, and
  /// [minReflowGap] the least above it, in font sizes.
  static QuranPageLayout compute({
    required QuranPageModel page,
    required Size size,
    required GlyphMeasurer measure,
    double fontScale = 1,
    double textSize = baseTextSize,
    double wordGap = wordGapPx,
    double minReflowGap = defaultMinReflowGap,
  }) {
    if (fontScale > 1) {
      return _computeReflowed(
          page: page,
          viewport: size,
          measure: measure,
          fontScale: fontScale,
          baseSize: textSize,
          minReflowGap: minReflowGap);
    }
    final lines = page.lines;
    final canvasWidth = size.width;
    final lineHeight = size.height / QuranConstants.linesPerPage;
    final topOffset = (size.height - lineHeight * lines.length) / 2;

    final lineLayouts = <LineLayout>[];
    final hitRects = <(WordModel, Rect)>[];

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lineTop = topOffset + i * lineHeight;
      final baseline = lineTop + lineHeight * 0.78;
      final words = line.words;

      if (line.lineType == LineModel.lineTypeSurahName ||
          line.lineType == LineModel.lineTypeBasmalah ||
          words.isEmpty) {
        lineLayouts.add(LineLayout(
          line: line,
          lineTop: lineTop,
          lineHeight: lineHeight,
          baseline: baseline,
          scaleX: 1,
          wordX: const [],
          wordWidths: const [],
        ));
        continue;
      }

      final widths = [for (final w in words) measure(w)];
      final totalWidth = widths.fold<double>(0, (a, b) => a + b);
      final minGapTotal = words.length > 1 ? wordGap * (words.length - 1) : 0.0;
      final scaleX = totalWidth + minGapTotal > canvasWidth
          ? canvasWidth / (totalWidth + minGapTotal)
          : 1.0;
      final virtualWidth = canvasWidth / scaleX;
      // The line is squeezed around the canvas's right edge, so that is where
      // it has to start.
      final xs = [
        for (final x in computeWordPositions(
          canvasWidth: virtualWidth,
          isCentered: line.isCentered,
          widths: widths,
          gap: wordGap,
        ))
          x + canvasWidth - virtualWidth,
      ];

      for (var w = 0; w < words.length; w++) {
        final left = canvasWidth - (canvasWidth - xs[w]) * scaleX;
        final right = canvasWidth - (canvasWidth - (xs[w] + widths[w])) * scaleX;
        hitRects.add((words[w], Rect.fromLTRB(left, lineTop, right, lineTop + lineHeight)));
      }

      lineLayouts.add(LineLayout(
        line: line,
        lineTop: lineTop,
        lineHeight: lineHeight,
        baseline: baseline,
        scaleX: scaleX,
        wordX: xs,
        wordWidths: widths,
      ));
    }
    return QuranPageLayout._(size, lineLayouts, hitRects);
  }

  static QuranPageLayout _computeReflowed({
    required QuranPageModel page,
    required Size viewport,
    required GlyphMeasurer measure,
    required double fontScale,
    required double baseSize,
    required double minReflowGap,
  }) {
    final width = viewport.width;
    final textSize = baseSize * fontScale;
    // The Mushaf page's own line spacing, kept readable on any screen shape.
    final lineHeight = (viewport.height / QuranConstants.linesPerPage)
            .clamp(baseSize * 2, baseSize * 2.4) *
        fontScale;

    final lines = <(LineModel, List<double>)>[];
    // The text lines between two headings flow together, so a surah's words
    // never mix with the next one's.
    var block = <LineModel>[];
    void flush() {
      if (block.isEmpty) return;
      lines.addAll(
          _reflow(block, width, textSize * minReflowGap, (w) => measure(w) * fontScale));
      block = [];
    }

    for (final line in page.lines) {
      if (line.lineType == LineModel.lineTypeSurahName ||
          line.lineType == LineModel.lineTypeBasmalah) {
        flush();
        lines.add((line, const []));
      } else if (line.words.isNotEmpty) {
        block.add(line);
      }
    }
    flush();

    final height = math.max(viewport.height, lineHeight * lines.length);
    final topOffset = (height - lineHeight * lines.length) / 2;
    final lineLayouts = <LineLayout>[];
    final hitRects = <(WordModel, Rect)>[];
    for (final (i, (line, widths)) in lines.indexed) {
      final lineTop = topOffset + i * lineHeight;
      final total = widths.fold<double>(0, (a, b) => a + b);
      // Only a single word wider than the screen is squeezed.
      final scaleX = total > width ? width / total : 1.0;
      final xs = [
        for (final x in _reflowedPositions(
            width: width / scaleX,
            widths: widths,
            isCentered: line.isCentered,
            maxGap: textSize * _maxReflowGap))
          x + width - width / scaleX,
      ];
      for (final (w, word) in line.words.indexed) {
        final left = width - (width - xs[w]) * scaleX;
        final right = width - (width - (xs[w] + widths[w])) * scaleX;
        hitRects.add((word, Rect.fromLTRB(left, lineTop, right, lineTop + lineHeight)));
      }
      lineLayouts.add(LineLayout(
        line: line,
        lineTop: lineTop,
        lineHeight: lineHeight,
        baseline: lineTop + lineHeight * 0.78,
        scaleX: scaleX,
        wordX: xs,
        wordWidths: widths,
      ));
    }
    return QuranPageLayout._(Size(width, height), lineLayouts, hitRects);
  }

  /// The words of [block] in lines no wider than [width], with their widths.
  static List<(LineModel, List<double>)> _reflow(
    List<LineModel> block,
    double width,
    double minGap,
    GlyphMeasurer measure,
  ) {
    final centered = block.every((l) => l.isCentered);
    final lines = <(LineModel, List<double>)>[];
    var words = <WordModel>[];
    var widths = <double>[];
    var used = 0.0;
    late LineModel source;

    void endLine({required bool isCentered}) {
      lines.add((source.copyWith(words: words, isCentered: isCentered), widths));
      words = [];
      widths = [];
      used = 0;
    }

    for (final line in block) {
      final lineWords = line.words;
      for (var i = 0; i < lineWords.length; i++) {
        final word = lineWords[i];
        final wordWidth = measure(word);
        // An aya's number stays on the line of its last word.
        final next = i + 1 < lineWords.length ? lineWords[i + 1] : null;
        final withNumber = next != null && next.isAyahNumber && !word.isAyahNumber
            ? wordWidth + minGap + measure(next)
            : wordWidth;
        final needed = withNumber <= width ? withNumber : wordWidth;
        if (words.isNotEmpty && used + minGap + needed > width) {
          endLine(isCentered: centered);
        }
        if (words.isEmpty) source = line;
        used += (words.isEmpty ? 0 : minGap) + wordWidth;
        words.add(word);
        widths.add(wordWidth);
      }
    }
    if (words.isNotEmpty) endLine(isCentered: block.last.isCentered);
    return lines;
  }
}

/// Space between the words of a reflowed line, in font sizes: at least the
/// first, and never stretched past the second to fill the line.
const defaultMinReflowGap = 0.08;
const _maxReflowGap = 0.8;

/// Right-to-left positions on a reflowed line: justified, or centred when it
/// [isCentered] or has too few words to fill the line.
List<double> _reflowedPositions({
  required double width,
  required List<double> widths,
  required bool isCentered,
  required double maxGap,
}) {
  final count = widths.length;
  final free = math.max(0.0, width - widths.fold<double>(0, (a, b) => a + b));
  var gap = count > 1 ? free / (count - 1) : 0.0;
  if (isCentered || gap > maxGap) gap = math.min(gap, maxGap / 4);
  var x = width - (free - gap * math.max(0, count - 1)) / 2;
  return [
    for (final w in widths)
      () {
        final left = x - w;
        x = left - gap;
        return left;
      }(),
  ];
}

/// Layout of one line. Word positions are in the line's own (un-scaled)
/// coordinates; the painter applies [scaleX] around the right edge.
class LineLayout {
  const LineLayout({
    required this.line,
    required this.lineTop,
    required this.lineHeight,
    required this.baseline,
    required this.scaleX,
    required this.wordX,
    required this.wordWidths,
  });

  final LineModel line;
  final double lineTop;
  final double lineHeight;
  final double baseline;
  final double scaleX;
  final List<double> wordX;
  final List<double> wordWidths;
}

/// Right-to-left word positions. Centred lines (and single-word lines) keep
/// the minimum gap and are centred; other lines are justified.
List<double> computeWordPositions({
  required double canvasWidth,
  required bool isCentered,
  required List<double> widths,
  double gap = wordGapPx,
}) {
  final count = widths.length;
  if (count == 0) return const [];
  final total = widths.fold<double>(0, (a, b) => a + b);
  final positions = List<double>.filled(count, 0);

  if (isCentered || count == 1) {
    final totalWithGaps = total + math.max(0, count - 1) * gap;
    var x = (canvasWidth + totalWithGaps) / 2;
    for (var i = 0; i < count; i++) {
      x -= widths[i];
      positions[i] = x;
      if (i < count - 1) x -= gap;
    }
  } else {
    final extra = math.max(0.0, canvasWidth - total);
    final spread = count > 1 ? extra / (count - 1) : 0.0;
    var x = canvasWidth - widths[0];
    for (var i = 0; i < count; i++) {
      positions[i] = x;
      if (i < count - 1) x -= widths[i + 1] + spread;
    }
  }
  return positions;
}
