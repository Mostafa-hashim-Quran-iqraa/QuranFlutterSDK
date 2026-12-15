import 'dart:math' as math;
import 'dart:ui';

import '../../models/quran_models.dart';
import '../../quran_constants.dart';

/// Gap kept between words, in logical pixels.
const wordGapPx = 1.0;

/// Measures the advance width of a glyph with the page font.
typedef GlyphMeasurer = double Function(String glyph);

/// Where every word of a page goes. Computed once per page/size and shared by
/// the painter and the hit-testing.
class QuranPageLayout {
  QuranPageLayout._(this.size, this.lines, this.hitRects);

  final Size size;
  final List<LineLayout> lines;

  /// Word → tap area, in widget coordinates (scale already applied).
  final List<(WordModel, Rect)> hitRects;

  /// The word under [position], if any.
  WordModel? wordAt(Offset position) {
    for (final (word, rect) in hitRects) {
      if (rect.contains(position)) return word;
    }
    return null;
  }

  /// The tap area of [word], in widget coordinates.
  Rect? rectOf(WordModel word) {
    for (final (w, rect) in hitRects) {
      if (w == word) return rect;
    }
    return null;
  }

  /// Lays out [page] on a canvas of [size]. The 16 Mushaf lines share the
  /// height evenly; a page with fewer lines is centred vertically.
  static QuranPageLayout compute({
    required QuranPageModel page,
    required Size size,
    required GlyphMeasurer measure,
  }) {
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

      final widths = [for (final w in words) measure(w.glyph)];
      final totalWidth = widths.fold<double>(0, (a, b) => a + b);
      final minGapTotal = words.length > 1 ? wordGapPx * (words.length - 1) : 0.0;
      final scaleX = totalWidth + minGapTotal > canvasWidth
          ? canvasWidth / (totalWidth + minGapTotal)
          : 1.0;
      final virtualWidth = canvasWidth / scaleX;
      final xs = computeWordPositions(
        canvasWidth: virtualWidth,
        isCentered: line.isCentered,
        widths: widths,
      );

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
}) {
  final count = widths.length;
  if (count == 0) return const [];
  final total = widths.fold<double>(0, (a, b) => a + b);
  final positions = List<double>.filled(count, 0);

  if (isCentered || count == 1) {
    final totalWithGaps = total + math.max(0, count - 1) * wordGapPx;
    var x = (canvasWidth + totalWithGaps) / 2;
    for (var i = 0; i < count; i++) {
      x -= widths[i];
      positions[i] = x;
      if (i < count - 1) x -= wordGapPx;
    }
  } else {
    final extra = math.max(0.0, canvasWidth - total);
    final gap = count > 1 ? extra / (count - 1) : 0.0;
    var x = canvasWidth - widths[0];
    for (var i = 0; i < count; i++) {
      positions[i] = x;
      if (i < count - 1) x -= widths[i + 1] + gap;
    }
  }
  return positions;
}
