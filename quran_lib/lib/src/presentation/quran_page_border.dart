import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'quran_frames.dart';

/// The part of a page's shorter side its border takes, on each side.
const quranBorderDepth = 0.055;

/// The most a border takes, on each side, in logical pixels.
const quranMaxBorderDepth = 40.0;

/// The room between the border and the text. A letter reaches 7.5 out of its
/// line on page 272 of Hafs, the furthest of all.
const quranBorderGap = 8.0;

/// Where the pieces of a page's border go: a corner of [corner] x [corner] in
/// each corner, and whole repeats of the side between them. Nothing of the
/// border is further than [depth] from the edge.
class QuranPageBorderLayout {
  const QuranPageBorderLayout._(
      this.width, this.height, this.corner, this.depth, this.columns, this.rows);

  final double width;
  final double height;
  final double corner;
  final double depth;

  /// Where the repeats of the upper and the lower side start, and where the
  /// last one ends.
  final List<double> columns;

  /// The same for the left and the right side.
  final List<double> rows;

  /// [cornerSize], [sideDepth] and [sideRepeat] are the pieces' sizes, as they
  /// are in the images. The border is [wantedDepth] deep, or up to an eighth
  /// more or less, so that the repeats are hardly stretched to fill the sides.
  static QuranPageBorderLayout compute({
    required double width,
    required double height,
    required double cornerSize,
    required double sideDepth,
    required double sideRepeat,
    required double wantedDepth,
  }) {
    final shorter = math.min(width, height);
    final wanted = math.min(wantedDepth / sideDepth, shorter / (2 * cornerSize));
    double repeats(double length, double scale) =>
        (length - 2 * cornerSize * scale) / (sideRepeat * scale);
    double stretch(double length, double scale) {
      final r = repeats(length, scale);
      return r <= 0 ? 0 : (math.log(r / math.max(1, r.round()))).abs();
    }

    double? best;
    var bestCost = double.infinity;
    for (var i = -12; i <= 12; i++) {
      final scale = wanted * (1 + i / 100);
      if (2 * cornerSize * scale > shorter) continue;
      final cost = math.max(stretch(width, scale), stretch(height, scale)) +
          math.log(scale / wanted).abs() / 4;
      if (cost < bestCost) {
        bestCost = cost;
        best = scale;
      }
    }
    final scale = best ?? wanted;
    final corner = math.min(cornerSize * scale, shorter / 2);
    List<double> edges(double length) {
      final count = math.max(1, repeats(length, scale).round());
      return [for (var i = 0; i <= count; i++) corner + (length - 2 * corner) * i / count];
    }

    return QuranPageBorderLayout._(
        width, height, corner, sideDepth * scale, edges(width), edges(height));
  }
}

/// The two pieces of a border.
class QuranPageBorderArt {
  const QuranPageBorderArt(this.corner, this.side);

  final ui.Image corner;
  final ui.Image side;

  static Future<QuranPageBorderArt?> load(QuranPageBorder border) async {
    final (corner, side) = (border.corner, border.side);
    if (corner == null || side == null) return null;
    final images = await Future.wait([QuranFrameImages.load(corner), QuranFrameImages.load(side)]);
    return QuranPageBorderArt(images[0], images[1]);
  }

  QuranPageBorderLayout layoutFor(Size size,
          {double depth = quranBorderDepth, double maxDepth = quranMaxBorderDepth}) =>
      QuranPageBorderLayout.compute(
        width: size.width,
        height: size.height,
        cornerSize: corner.width.toDouble(),
        sideDepth: side.width.toDouble(),
        sideRepeat: side.height.toDouble(),
        wantedDepth: math.min(math.min(size.width, size.height) * depth, maxDepth),
      );
}

/// Draws the border of [layout] with [art].
void paintQuranPageBorder(
    Canvas canvas, QuranPageBorderLayout layout, QuranPageBorderArt art, Paint paint) {
  final w = layout.width;
  final h = layout.height;
  // x' = a x + b y + c, y' = d x + e y + f.
  Float64List affine(double a, double b, double c, double d, double e, double f) =>
      Float64List.fromList([a, d, 0, 0, b, e, 0, 0, 0, 0, 1, 0, c, f, 0, 1]);
  Rect whole(ui.Image image) =>
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

  void side(List<double> edges, Float64List place) {
    canvas
      ..save()
      ..transform(place);
    for (var i = 1; i < edges.length; i++) {
      canvas.drawImageRect(art.side, whole(art.side),
          Rect.fromLTRB(0, edges[i - 1], layout.depth, edges[i]), paint);
    }
    canvas.restore();
  }

  side(layout.rows, affine(1, 0, 0, 0, 1, 0));
  side(layout.rows, affine(-1, 0, w, 0, 1, 0));
  // The upper and the lower side are the left one with x and y swapped.
  side(layout.columns, affine(0, 1, 0, 1, 0, 0));
  side(layout.columns, affine(0, 1, 0, -1, 0, h));
  for (final x in const [1.0, -1.0]) {
    for (final y in const [1.0, -1.0]) {
      canvas
        ..save()
        ..transform(affine(x, 0, x < 0 ? w : 0, 0, y, y < 0 ? h : 0))
        ..drawImageRect(art.corner, whole(art.corner),
            Rect.fromLTWH(0, 0, layout.corner, layout.corner), paint)
        ..restore();
    }
  }
}

/// [child] inside a page's [border], which is never drawn over it.
///
/// [color] is that of the border; its own colours when null. [depth] is how
/// much of the shorter side the border takes, on each side: in a small
/// picture of a page it has to be more than on the page, for the drawing to
/// be seen.
class QuranPageBorderBox extends StatefulWidget {
  const QuranPageBorderBox({
    super.key,
    required this.border,
    this.color,
    this.depth = quranBorderDepth,
    this.maxDepth = quranMaxBorderDepth,
    this.gap = quranBorderGap,
    required this.child,
  });

  final QuranPageBorder border;
  final Color? color;
  final double depth;
  final double maxDepth;
  final double gap;
  final Widget child;

  @override
  State<QuranPageBorderBox> createState() => _QuranPageBorderBoxState();
}

class _QuranPageBorderBoxState extends State<QuranPageBorderBox> {
  QuranPageBorderArt? _art;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(QuranPageBorderBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.border != widget.border) _load();
  }

  /// Called where a build follows anyway.
  Future<void> _load() async {
    final border = widget.border;
    if (border.corner == null) {
      _art = null;
      _loaded = true;
      return;
    }
    QuranPageBorderArt? art;
    try {
      art = await QuranPageBorderArt.load(border);
    } on Object catch (e) {
      debugPrint('quran_lib: the border $border was not loaded: $e');
    }
    if (!mounted || widget.border != border) return;
    setState(() {
      _art = art;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final art = _art;
    // Not the text without its border first: it would change its size.
    if (!_loaded) return const SizedBox.expand();
    if (art == null || widget.border == QuranPageBorder.none) return widget.child;
    return LayoutBuilder(builder: (context, constraints) {
      final layout =
          art.layoutFor(constraints.biggest, depth: widget.depth, maxDepth: widget.maxDepth);
      return CustomPaint(
        painter: _QuranPageBorderPainter(layout, art, widget.color),
        child: Padding(
          padding: EdgeInsets.all(layout.depth + widget.gap),
          child: widget.child,
        ),
      );
    });
  }
}

class _QuranPageBorderPainter extends CustomPainter {
  _QuranPageBorderPainter(this.layout, this.art, this.color);

  final QuranPageBorderLayout layout;
  final QuranPageBorderArt art;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.medium
      ..colorFilter = quranOrnamentFilter(color);
    paintQuranPageBorder(canvas, layout, art, paint);
  }

  @override
  bool shouldRepaint(_QuranPageBorderPainter old) =>
      old.layout.width != layout.width ||
      old.layout.height != layout.height ||
      old.art != art ||
      old.color != color;
}
