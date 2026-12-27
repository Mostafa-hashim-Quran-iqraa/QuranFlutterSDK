import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../models/quran_models.dart';
import 'quran_page_layout.dart';
import 'quran_page_painter.dart';

/// One page's shaped words, their places, and pictures of its lines. Shaping
/// and drawing a page take longer than a frame, so [QuranPageCache] does both
/// before the page is turned to.
class QuranPreparedPage extends ChangeNotifier {
  QuranPreparedPage({
    required this.page,
    required this.style,
    required this.errorWords,
    required this.images,
  }) : _pending = Queue.of([for (final line in page.lines) ...line.words]);

  final QuranPageModel page;
  final QuranPageStyle style;

  /// Locations of this page's words in the error colour.
  final Set<String> errorWords;
  final QuranPageImages images;

  final Queue<WordModel> _pending;
  final _words = <WordModel, QuranShapedWord>{};
  QuranPageLayout? _layout;
  Size? _size;
  double _pixelRatio = 1;
  List<_Strip> _strips = const [];

  /// The lines under the strips, and their recordings, two lines each.
  List<LineLayout> _below = const [];
  final _recorded = <ui.Picture>[];

  /// How many widgets show it now.
  int users = 0;

  bool get isShaped => _pending.isEmpty;
  bool get needsImages => _strips.any((s) => s.needsImage);

  bool get needsRecording => _recorded.length * _linesPerRecording < _below.length;
  static const _linesPerRecording = 2;

  void recordNext() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final line
        in _below.skip(_recorded.length * _linesPerRecording).take(_linesPerRecording)) {
      _paintLine(canvas, line);
    }
    _recorded.add(recorder.endRecording());
  }

  void shapeSome(int count) {
    for (var i = 0; i < count && _pending.isNotEmpty; i++) {
      final word = _pending.removeFirst();
      _words[word] = QuranShapedWord(word, style,
          isError: errorWords.contains(word.location));
    }
  }

  QuranPageLayout layoutFor(Size size, double pixelRatio) {
    if (_layout case final layout? when _size == size && _pixelRatio == pixelRatio) {
      return layout;
    }
    shapeSome(_pending.length);
    final scale = style.textSize / style.baseTextSize;
    final layout = QuranPageLayout.compute(
      page: page,
      size: size,
      fontScale: scale,
      textSize: style.baseTextSize,
      wordGap: style.wordGap,
      minReflowGap: style.minReflowGap,
      measure: (word) => _words[word]!.width / scale,
    );
    dropImages();
    _dropRecordings();
    _size = size;
    _pixelRatio = pixelRatio;
    // Only what shows before scrolling down is worth a picture.
    final top = [
      for (final line in layout.lines)
        if (line.lineTop + line.lineHeight <= size.height + 1) line,
    ];
    _below = layout.lines.sublist(top.length);
    _strips = [
      for (var i = 0; i < top.length; i += _Strip.lines)
        _Strip(top.sublist(i, math.min(i + _Strip.lines, top.length)), size.width,
            style.horizontalPadding, pixelRatio),
    ];
    return _layout = layout;
  }

  /// Draws the next strip that has no picture yet.
  Future<void> drawNextImage() async {
    final strip = _strips.firstWhere((s) => s.needsImage);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(_pixelRatio)
      ..translate(-strip.rect.left, -strip.rect.top);
    for (final line in strip.content) {
      _paintLine(canvas, line);
    }
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        (strip.rect.width * _pixelRatio).round(),
        (strip.rect.height * _pixelRatio).round(),
      );
      if (_strips.contains(strip)) {
        strip.image = image;
        notifyListeners();
      } else {
        image.dispose();
      }
    } on Object catch (e) {
      strip.failed = true;
      debugPrint('quran_lib: page ${page.pageNumber} is drawn as text: $e');
    } finally {
      picture.dispose();
    }
  }

  /// Leaves out the words of [hidden], by their locations: the lines that have
  /// one are drawn as text, not from their picture.
  void paint(Canvas canvas, {Set<String> hidden = const {}}) {
    bool isWhole(Iterable<LineLayout> lines) =>
        hidden.isEmpty ||
        !lines.any((l) => l.line.words.any((w) => hidden.contains(w.location)));
    for (final strip in _strips) {
      final image = strip.image;
      if (image != null && isWhole(strip.content)) {
        canvas.drawImageRect(
          image,
          Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
          strip.rect,
          Paint()..filterQuality = FilterQuality.low,
        );
      } else {
        for (final line in strip.content) {
          _paintLine(canvas, line, hidden);
        }
      }
    }
    while (needsRecording) {
      recordNext();
    }
    for (final (i, picture) in _recorded.indexed) {
      final lines = _below.skip(i * _linesPerRecording).take(_linesPerRecording);
      if (isWhole(lines)) {
        canvas.drawPicture(picture);
      } else {
        for (final line in lines) {
          _paintLine(canvas, line, hidden);
        }
      }
    }
  }

  void _paintLine(Canvas canvas, LineLayout line, [Set<String> hidden = const {}]) =>
      paintQuranLine(canvas, line, _size!.width, style, images, _words,
          hidden: hidden);

  void dropImages() {
    for (final strip in _strips) {
      strip.image?.dispose();
      strip.image = null;
    }
  }

  void _dropRecordings() {
    for (final picture in _recorded) {
      picture.dispose();
    }
    _recorded.clear();
  }

  @override
  void dispose() {
    dropImages();
    _dropRecordings();
    _below = const [];
    _strips = const [];
    for (final word in _words.values) {
      word.dispose();
    }
    super.dispose();
  }
}

/// A few lines in one picture. Its lines' marks can reach into the next
/// strip's, so the picture is half a line larger on both sides.
class _Strip {
  _Strip(this.content, double width, double padding, double pixelRatio)
      : rect = _rect(content, width, padding, pixelRatio);

  static const lines = 4;

  final List<LineLayout> content;
  final Rect rect;
  ui.Image? image;

  /// The device refused the picture: the lines stay drawn as text.
  bool failed = false;

  bool get needsImage => image == null && !failed;

  static Rect _rect(
      List<LineLayout> content, double width, double padding, double pixelRatio) {
    final margin = content.first.lineHeight / 2;
    // On whole pixels, so the picture is as sharp as the text.
    double down(double x) => (x * pixelRatio).floorToDouble() / pixelRatio;
    double up(double x) => (x * pixelRatio).ceilToDouble() / pixelRatio;
    return Rect.fromLTRB(
      down(-padding),
      down(content.first.lineTop - margin),
      up(width + padding),
      up(content.last.lineTop + content.last.lineHeight + margin),
    );
  }
}

/// Keeps the pages around the current one ready to be drawn, a little at a
/// time so that a page turn is never held up.
class QuranPageCache {
  QuranPageCache({
    required this.pageAt,
    required this.styleFor,
    required this.errorWords,
    required this.images,
  });

  final QuranPageModel? Function(int index) pageAt;

  /// Null until the page's font is loaded.
  final QuranPageStyle? Function(int index) styleFor;
  final Set<String> Function() errorWords;
  final QuranPageImages Function() images;

  /// How far from the current page the words are shaped, and drawn.
  static const _shapedRange = 3;
  static const _drawnRange = 2;
  static const _wordsPerStep = 6;

  final _pages = <int, QuranPreparedPage>{};
  Size? _size;
  double _pixelRatio = 1;
  int _current = 0;
  int _direction = 1;
  Timer? _timer;
  bool _drawing = false;
  bool _disposed = false;

  /// True while a finger moves the page: nothing is drawn ahead then.
  bool get isHeld => _held;
  bool _held = false;
  set isHeld(bool value) {
    _held = value;
    if (!value) schedule();
  }

  void moveTo(int index) {
    if (index != _current) _direction = index > _current ? 1 : -1;
    _current = index;
    schedule();
  }

  /// The page for a widget of [size], ready to paint.
  QuranPreparedPage? obtain(int index, Size size, double pixelRatio) {
    final prepared = _prepare(index);
    prepared?.layoutFor(size, pixelRatio);
    _size = size;
    _pixelRatio = pixelRatio;
    schedule();
    return prepared;
  }

  QuranPreparedPage? _prepare(int index) {
    final page = pageAt(index);
    final style = page == null ? null : styleFor(index);
    if (page == null || style == null) return null;
    final all = errorWords();
    final errors = all.isEmpty
        ? const <String>{}
        : {
            for (final line in page.lines)
              for (final word in line.words)
                if (all.contains(word.location)) word.location!,
          };
    final old = _pages[index];
    if (old != null &&
        identical(old.page, page) &&
        old.style == style &&
        old.images == images() &&
        setEquals(old.errorWords, errors)) {
      return old;
    }
    if (old != null) _retire(old);
    return _pages[index] = QuranPreparedPage(
        page: page, style: style, errorWords: errors, images: images());
  }

  /// Pages replaced while still on the screen, until their widget lets go.
  final _retired = <QuranPreparedPage>{};

  void _retire(QuranPreparedPage page) {
    if (page.users == 0) {
      page.dispose();
    } else {
      _retired.add(page);
    }
  }

  void release(QuranPreparedPage page) {
    page.users--;
    if (page.users == 0 && _retired.remove(page)) page.dispose();
  }

  /// Frees the pictures that are not on the screen.
  void trim() {
    for (final page in _pages.values) {
      if (page.users == 0) page.dropImages();
    }
  }

  void schedule() {
    if (_disposed || _size == null || _drawing) return;
    _timer ??= Timer(Duration.zero, _step);
  }

  void _step() {
    _timer = null;
    _pages.removeWhere((index, page) {
      final distance = (index - _current).abs();
      if (distance > _drawnRange && page.users == 0) page.dropImages();
      if (distance <= _shapedRange || page.users > 0) return false;
      page.dispose();
      return true;
    });
    final order = [
      _current,
      for (var i = 1; i <= _shapedRange; i++) ...[
        _current + i * _direction,
        _current - i * _direction,
      ],
    ];
    for (final index in order) {
      final page = _prepare(index);
      if (page == null) continue;
      if (!page.isShaped) {
        page.shapeSome(_wordsPerStep);
        return schedule();
      }
      page.layoutFor(_size!, _pixelRatio);
      if (page.needsRecording) {
        page.recordNext();
        return schedule();
      }
      if (!_held && (index - _current).abs() <= _drawnRange && page.needsImages) {
        _drawing = true;
        page.drawNextImage().whenComplete(() {
          _drawing = false;
          schedule();
        });
        return;
      }
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    for (final page in [..._pages.values, ..._retired]) {
      page.dispose();
    }
    _pages.clear();
    _retired.clear();
  }
}
