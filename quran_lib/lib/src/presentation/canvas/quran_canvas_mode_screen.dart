import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../models/quran_models.dart';
import '../../quran_constants.dart';
import '../../util/arabic_utils.dart';
import '../quran_aya_range.dart';
import '../quran_colors.dart';
import '../quran_data_guard.dart';
import '../quran_frames.dart';
import '../quran_lib_strings.dart';
import '../quran_page_border.dart';
import '../quran_page_navigator.dart';
import '../quran_pages_controller.dart';
import '../widgets/quran_quarter_toast.dart';
import '../widgets/quran_status_views.dart';
import 'quran_page_cache.dart';
import 'quran_page_layout.dart';
import 'quran_page_painter.dart';
import 'quran_page_physics.dart';

/// Called on long-press of a word.
///
/// * [highlightType]  the active [QuranConstants] highlight type
/// * [word]           the pressed word
/// * [wordRect]       the word's bounds in global (screen) coordinates
/// * [ayah]           the selected aya number (aya mode) or null (word mode)
/// * [ayahWords]      every word of that aya on this page
/// * [pageNumber]     1-based page number
typedef QuranWordLongPressCallback = void Function(
  int highlightType,
  WordModel word,
  Rect wordRect,
  int? ayah,
  List<WordModel> ayahWords,
  int pageNumber,
);

/// Mushaf pager drawn on a canvas (the Android `QuranPageCanvasModeScreen`).
///
/// Wraps itself in a [QuranDataGuard], so the assets are downloaded on first
/// use.
class QuranPageCanvasModeScreen extends StatefulWidget {
  const QuranPageCanvasModeScreen({
    super.key,
    this.quranPagesVersion = QuranConstants.versionKingFahd1441,
    this.isReversePager = false,
    this.pageBackground = QuranColors.white,
    this.fontColor = QuranColors.black,
    this.showHeader = true,
    this.headerColor,
    this.showQuarterToast = false,
    this.suraHeaderColor = QuranColors.greenDark,
    this.suraFrame = QuranSuraFrame.classic,
    this.pageBorder = QuranPageBorder.none,
    this.pageBorderColor,
    this.suraNameColor = QuranColors.greenDark,
    this.highlightColor = QuranColors.colorPrimaryMoreLight,
    this.ayahNumberColor = QuranColors.redLight,
    this.highlightType = QuranConstants.highlightTypeAya,
    this.isSurahClickable = false,
    this.isJuzClickable = false,
    this.isFontBold = false,
    this.fontScale = 1,
    this.pageToOpen = 0,
    this.ayaNumberInSuraToHighlight = -1,
    this.surahIdToHighlight = -1,
    this.bookmarkedAyas = const [],
    this.bookmarkHighlightColor = QuranColors.bookmarkHighlight,
    this.highlightedRanges = const [],
    this.errorWordLocations = const {},
    this.errorHighlightColor = QuranColors.errorHighlight,
    this.errorBackgroundColor,
    this.hiddenWordLocations = const {},
    this.focusedWordLocation,
    this.focusedWordColor = QuranColors.colorPrimaryMoreLight,
    this.onClickJuzName,
    this.onClickSurahName,
    this.onWordLongPressed,
    this.onWordClicked,
    this.onPageTap,
    this.onPageChanged,
    this.navigator,
    this.loadingBuilder,
    this.errorBuilder,
  });

  /// [QuranConstants.versionKingFahd1441] or
  /// [QuranConstants.versionKingFahd1441Colored] for Hafs, or one of the other
  /// riwayat: [QuranConstants.versionWarsh], [QuranConstants.versionQalun],
  /// [QuranConstants.versionShubah], [QuranConstants.versionDuri] or
  /// [QuranConstants.versionSusi].
  final int quranPagesVersion;

  /// Reverses the pager direction. The pager already follows the ambient
  /// [Directionality] (right-to-left in Arabic), so this is only needed to
  /// get Mushaf order inside a left-to-right app.
  final bool isReversePager;
  final Color pageBackground;
  final Color fontColor;

  /// Shows the juz and surah names above every page.
  final bool showHeader;

  /// Colour of those names; [fontColor] when null.
  final Color? headerColor;

  /// Names the hizb, or its quarter, half or three quarters, in a short message
  /// when the reader turns to the page where it starts. It is drawn in
  /// [fontColor], with [pageBackground] for the text.
  final bool showQuarterToast;

  /// Colour of the [suraFrame]; its own colours when null.
  final Color? suraHeaderColor;

  /// The frame around the names of the surahs.
  final QuranSuraFrame suraFrame;

  /// The border around the text of every page. The text gets smaller to stay
  /// inside it.
  final QuranPageBorder pageBorder;

  /// Its colour; its own colours when null.
  final Color? pageBorderColor;
  final Color suraNameColor;
  final Color highlightColor;
  final Color ayahNumberColor;

  /// [QuranConstants.highlightTypeAya] or [QuranConstants.highlightTypeWord].
  final int highlightType;
  final bool isSurahClickable;
  final bool isJuzClickable;
  final bool isFontBold;

  /// Size of the text. At 1 (or less) the page is the printed Mushaf's, line
  /// by line. Above it, the words of the page flow into more lines and the
  /// page scrolls down; every page keeps its own words.
  final double fontScale;

  /// Page to open (1–604). Changing it later animates to that page.
  final int pageToOpen;

  /// Aya (number inside its surah) to highlight, with [surahIdToHighlight].
  final int ayaNumberInSuraToHighlight;
  final int surahIdToHighlight;

  /// `(surahId, ayaNumber)` pairs drawn with [bookmarkHighlightColor].
  final List<(int, int)> bookmarkedAyas;
  final Color bookmarkHighlightColor;

  /// Ayas highlighted together, each range in its own colour, such as a daily
  /// portion. Bookmarks and the selection are drawn over them.
  final List<QuranAyaRange> highlightedRanges;

  /// Word locations (`surah:ayah:word`) drawn with [errorHighlightColor].
  final Set<String> errorWordLocations;
  final Color errorHighlightColor;

  /// Drawn behind the [errorWordLocations] when it is given: the letters of
  /// the tajweed fonts have colors of their own, and do not take another.
  final Color? errorBackgroundColor;

  /// Word locations (`surah:ayah:word`) that are not drawn, for a reader who
  /// tests what is memorized. Their places stay empty, and still take taps.
  final Set<String> hiddenWordLocations;

  /// The location of one word drawn over [focusedWordColor], such as the word
  /// that is being read. An enlarged page scrolls to keep it in sight, and so
  /// does whatever the pages are inside of.
  final String? focusedWordLocation;
  final Color focusedWordColor;

  final ValueChanged<ChapterModel>? onClickJuzName;
  final ValueChanged<SurahModel>? onClickSurahName;
  final QuranWordLongPressCallback? onWordLongPressed;

  /// A word was tapped: `(word, pageNumber)`.
  final void Function(WordModel word, int pageNumber)? onWordClicked;

  /// The page was tapped (also called after [onWordClicked]), e.g. to clear an
  /// external highlight or toggle the app bars.
  final VoidCallback? onPageTap;

  /// The visible page changed (1-based). Also called for the initial page.
  final ValueChanged<int>? onPageChanged;

  /// Optional: move the pager from outside with [QuranPageNavigator.goToPage].
  final QuranPageNavigator? navigator;

  /// Replace the SDK's own progress and error screens.
  final QuranLoadingBuilder? loadingBuilder;
  final QuranErrorBuilder? errorBuilder;

  @override
  State<QuranPageCanvasModeScreen> createState() =>
      _QuranPageCanvasModeScreenState();
}

class _QuranPageCanvasModeScreenState extends State<QuranPageCanvasModeScreen> {
  @override
  Widget build(BuildContext context) {
    return QuranDataGuard(
      versionNumber: widget.quranPagesVersion,
      loadingBuilder: widget.loadingBuilder,
      errorBuilder: widget.errorBuilder,
      child: _QuranCanvasPager(config: widget),
    );
  }
}

class _QuranCanvasPager extends StatefulWidget {
  const _QuranCanvasPager({required this.config});
  final QuranPageCanvasModeScreen config;

  @override
  State<_QuranCanvasPager> createState() => _QuranCanvasPagerState();
}

class _QuranCanvasPagerState extends State<_QuranCanvasPager>
    with WidgetsBindingObserver {
  final _controller = QuranPagesController();
  final _turn = QuranPageTurn();
  late final _cache = QuranPageCache(
    // The pages around the first ones are asked for too.
    pageAt: (index) => index < 0 ? null : _controller.pages.elementAtOrNull(index),
    styleFor: _styleFor,
    errorWords: () => config.errorWordLocations,
    images: () => QuranPageImages(
      suraHeader: _frameImage,
      basmala: _controller.basmalaImage,
    ),
  );

  /// The picture of [QuranPageCanvasModeScreen.suraFrame], once loaded.
  ui.Image? _frameImage;
  bool _isFrameReady = false;

  /// How much smaller the text is inside a page border: the same on every
  /// page, since they all have one size.
  double _textScale = 1;

  void _loadFrame() {
    final frame = config.suraFrame;
    final asset = frame.image;
    _frameImage = null;
    _isFrameReady = asset == null;
    if (asset == null) return;
    QuranFrameImages.load(asset).then<ui.Image?>((image) => image, onError: (Object e) {
      debugPrint('quran_lib: the frame $frame was not loaded: $e');
      return null;
    }).then((image) {
      if (!mounted || config.suraFrame != frame) return;
      setState(() {
        _frameImage = image;
        _isFrameReady = true;
      });
      _cache.schedule();
    });
  }

  /// Called by a page with the scale of its text, before it is drawn.
  void _reportTextScale(double scale) {
    if ((scale - _textScale).abs() < 1e-6) return;
    _textScale = scale;
    // The pages already built have the old one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }
  late PageController _pageController;
  int _currentPage = 0;
  final _visiblePage = ValueNotifier(0);

  QuranPageStyle? _styleFor(int index) {
    final fontFamily = _controller.fontFamilyForPage(index + 1);
    if (fontFamily == null || !_isFrameReady) return null;
    final riwaya = _controller.riwaya;
    final hasBorder = config.pageBorder != QuranPageBorder.none;
    final base = baseTextSize * (hasBorder ? _textScale : 1);
    return QuranPageStyle(
      fontFamily: fontFamily,
      textSize: base * math.max(1, config.fontScale),
      baseTextSize: base,
      fontColor: config.fontColor,
      highlightColor: config.highlightColor,
      ayahNumberColor: config.ayahNumberColor,
      suraHeaderColor: config.suraHeaderColor,
      suraNameColor: config.suraNameColor,
      bookmarkHighlightColor: config.bookmarkHighlightColor,
      errorHighlightColor: config.errorHighlightColor,
      isBold: config.isFontBold,
      highlightType: config.highlightType,
      horizontalPadding: hasBorder ? 0 : _QuranPageItem._horizontalPadding,
      // The name is a drawing with room around it in Hafs, and text in the others.
      suraNameFontFamily: riwaya == null ? surahNameFontFamily : riwayaFontFamily(riwaya),
      suraNamePackage: riwaya == null ? quranLibPackage : null,
      suraNameScale: riwaya == null ? 1.4 : 1,
      isSuraHeaderSilhouette: config.suraFrame.isSilhouette,
      isTextFont: riwaya != null,
    );
  }

  QuranPageCanvasModeScreen get config => widget.config;

  static int _indexOf(int page) => page.clamp(1, QuranConstants.totalPages) - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadFrame();
    _currentPage = _indexOf(config.pageToOpen);
    _visiblePage.value = _currentPage + 1;
    _cache.moveTo(_currentPage);
    // A page's font has loaded, or all the pages.
    _controller.addListener(_cache.schedule);
    _pageController = PageController(initialPage: _currentPage);
    _controller.load(config.quranPagesVersion);
    _controller.preloadFontsAround(_currentPage + 1, range: 3);
    config.navigator?.addListener(_onNavigatorRequest);
    config.navigator?.reportCurrentPage(_currentPage + 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) config.onPageChanged?.call(_currentPage + 1);
    });
  }

  @override
  void didHaveMemoryPressure() => _cache.trim();

  void _onNavigatorRequest() {
    final page = config.navigator?.requestedPage;
    if (page != null) _goTo(page);
  }

  void _goTo(int page) {
    final target = _indexOf(page);
    // Start loading the target font so it is ready when the animation ends.
    _controller.preloadFontsAround(page, range: 1);
    if (target != _currentPage && _pageController.hasClients) {
      _turn.reset();
      _pageController.animateToPage(target,
          duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
    }
  }

  @override
  void didUpdateWidget(covariant _QuranCanvasPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config.quranPagesVersion != config.quranPagesVersion) {
      _controller.load(config.quranPagesVersion);
    }
    if (oldWidget.config.suraFrame != config.suraFrame) _loadFrame();
    if (oldWidget.config.navigator != config.navigator) {
      oldWidget.config.navigator?.removeListener(_onNavigatorRequest);
      config.navigator?.addListener(_onNavigatorRequest);
    }
    if (oldWidget.config.pageToOpen != config.pageToOpen && config.pageToOpen > 0) {
      _goTo(config.pageToOpen);
    }
  }

  @override
  void dispose() {
    config.navigator?.removeListener(_onNavigatorRequest);
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    _visiblePage.dispose();
    _controller.removeListener(_cache.schedule);
    _cache.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    _currentPage = index;
    _visiblePage.value = index + 1;
    _cache.moveTo(index);
    config.navigator?.reportCurrentPage(index + 1);
    _controller.preloadFontsAround(index + 1, range: 3);
    config.onPageChanged?.call(index + 1);
  }

  @override
  Widget build(BuildContext context) {
    final strings = QuranLibStrings.of(context);
    return ColoredBox(
      color: config.pageBackground,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (_controller.isLoading) {
            return config.loadingBuilder?.call(context, null) ?? const QuranLoader();
          }
          if (_controller.hasError) {
            void retry() => _controller.load(config.quranPagesVersion);
            if (config.errorBuilder case final error?) return error(context, retry);
            return QuranErrorView(
              title: strings.error,
              message: strings.errorLoadingQuran,
              retryLabel: strings.tryAgain,
              onRetry: retry,
            );
          }
          final bookmarkKeys = {
            for (final (s, a) in config.bookmarkedAyas) QuranPageHighlight.ayaKey(s, a),
          };
          return QuranQuarterToast(
            enabled: config.showQuarterToast,
            version: config.quranPagesVersion,
            page: _visiblePage,
            background: config.fontColor,
            foreground: config.pageBackground,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Listener(
                onPointerDown: (_) => _cache.isHeld = true,
                onPointerUp: (_) => _cache.isHeld = false,
                onPointerCancel: (_) => _cache.isHeld = false,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _turn.onNotification,
                  child: PageView.builder(
                    controller: _pageController,
                    reverse: config.isReversePager,
                    // The physics below do it.
                    pageSnapping: false,
                    physics: QuranPagePhysics(_turn),
                    itemCount: QuranConstants.totalPages,
                    onPageChanged: _onPageChanged,
                    itemBuilder: (context, index) {
                      if (index >= _controller.pages.length) return const SizedBox.expand();
                      return _QuranPageItem(
                        key: ValueKey(index),
                        index: index,
                        cache: _cache,
                        page: _controller.pages[index],
                        style: _styleFor,
                        onTextScale: _reportTextScale,
                        config: config,
                        bookmarkKeys: bookmarkKeys,
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Header (juz + surah names) + canvas body + page number.
class _QuranPageItem extends StatelessWidget {
  const _QuranPageItem({
    super.key,
    required this.index,
    required this.cache,
    required this.page,
    required this.style,
    required this.onTextScale,
    required this.config,
    required this.bookmarkKeys,
  });

  final int index;
  final QuranPageCache cache;
  final QuranPageModel page;

  /// Null until the page's font is loaded.
  final QuranPageStyle? Function(int index) style;
  final ValueChanged<double> onTextScale;
  final QuranPageCanvasModeScreen config;
  final Set<int> bookmarkKeys;

  static const _horizontalPadding = 10.0;

  /// Between a page's border and the sides of the screen.
  static const _borderMargin = 3.0;

  @override
  Widget build(BuildContext context) {
    final numberStyle = TextStyle(color: config.fontColor, fontSize: 14);
    final headerStyle =
        numberStyle.copyWith(color: config.headerColor ?? config.fontColor);
    return Column(
      children: [
        if (config.showHeader) Padding(
          padding: const EdgeInsets.symmetric(horizontal: _horizontalPadding),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _HeaderText(
                text: page.chapterModel.nameAr ?? '',
                style: headerStyle,
                clickable: config.isJuzClickable,
                onTap: () => config.onClickJuzName?.call(page.chapterModel),
              ),
              _HeaderText(
                text: page.surahModel.nameAr ?? '',
                style: headerStyle,
                clickable: config.isSurahClickable,
                onTap: () => config.onClickSurahName?.call(page.surahModel),
              ),
            ],
          ),
        ),
        Expanded(child: _body()),
        Text(toArabicNumber(page.pageNumber), style: numberStyle),
      ],
    );
  }
}

extension on _QuranPageItem {
  Widget _body() {
    if (config.pageBorder == QuranPageBorder.none) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: _QuranPageItem._horizontalPadding),
        child: _page(style(index)),
      );
    }
    return LayoutBuilder(builder: (context, outer) {
      final plainWidth = outer.maxWidth - _QuranPageItem._horizontalPadding * 2;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: _QuranPageItem._borderMargin),
        child: QuranPageBorderBox(
          border: config.pageBorder,
          color: config.pageBorderColor,
          child: LayoutBuilder(builder: (context, inner) {
            onTextScale(plainWidth > 0 ? inner.maxWidth / plainWidth : 1);
            return _page(style(index));
          }),
        ),
      );
    });
  }

  Widget _page(QuranPageStyle? style) => style == null
      // Font not ready yet: a small spinner instead of a blank page.
      ? Center(
          child: SizedBox.square(
            dimension: 32,
            child: CircularProgressIndicator(
                color: config.suraHeaderColor ?? config.fontColor, strokeWidth: 2),
          ),
        )
      : QuranCanvasPage(
          index: index,
          cache: cache,
          page: page,
          style: style,
          ayaNumberToHighlight: config.ayaNumberInSuraToHighlight,
          surahIdToHighlight: config.surahIdToHighlight,
          bookmarkedAyaKeys: bookmarkKeys,
          highlightedRanges: config.highlightedRanges,
          hiddenWords: config.hiddenWordLocations,
          errorWords: config.errorWordLocations,
          errorBackgroundColor: config.errorBackgroundColor,
          focusedWord: config.focusedWordLocation,
          focusedWordColor: config.focusedWordColor,
          onWordLongPressed: config.onWordLongPressed,
          onWordClicked: config.onWordClicked,
          onPageTap: config.onPageTap,
        );
}

class _HeaderText extends StatelessWidget {
  const _HeaderText({
    required this.text,
    required this.style,
    required this.clickable,
    required this.onTap,
  });

  final String text;
  final TextStyle style;
  final bool clickable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: clickable ? onTap : null,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: style.copyWith(
          decoration: clickable ? TextDecoration.underline : TextDecoration.none,
          decorationColor: style.color,
        ),
      ),
    );
  }
}

/// One page drawn on a canvas, with tap / long-press on words.
class QuranCanvasPage extends StatefulWidget {
  const QuranCanvasPage({
    super.key,
    required this.index,
    required this.cache,
    required this.page,
    required this.style,
    this.ayaNumberToHighlight = -1,
    this.surahIdToHighlight = -1,
    this.bookmarkedAyaKeys = const {},
    this.highlightedRanges = const [],
    this.hiddenWords = const {},
    this.errorWords = const {},
    this.errorBackgroundColor,
    this.focusedWord,
    this.focusedWordColor,
    this.onWordLongPressed,
    this.onWordClicked,
    this.onPageTap,
  });

  final int index;
  final QuranPageCache cache;
  final QuranPageModel page;
  final QuranPageStyle style;
  final int ayaNumberToHighlight;
  final int surahIdToHighlight;
  final Set<int> bookmarkedAyaKeys;
  final List<QuranAyaRange> highlightedRanges;
  final Set<String> hiddenWords;
  final Set<String> errorWords;
  final Color? errorBackgroundColor;
  final String? focusedWord;
  final Color? focusedWordColor;
  final QuranWordLongPressCallback? onWordLongPressed;
  final void Function(WordModel word, int pageNumber)? onWordClicked;
  final VoidCallback? onPageTap;

  @override
  State<QuranCanvasPage> createState() => _QuranCanvasPageState();
}

class _QuranCanvasPageState extends State<QuranCanvasPage> {
  WordModel? _selectedWord;
  int? _selectedAyah;
  int? _selectedSurah;

  QuranPreparedPage? _prepared;
  QuranPageLayout? _layout;

  final _scroll = ScrollController();

  late Map<(int, int), List<WordModel>> _wordsByAyah;

  @override
  void initState() {
    super.initState();
    _indexWords();
    _revealHighlight();
    _revealFocused();
  }

  @override
  void dispose() {
    _scroll.dispose();
    if (_prepared case final page?) widget.cache.release(page);
    super.dispose();
  }

  /// Scrolls an enlarged page to the aya highlighted from outside.
  void _revealHighlight() {
    if (widget.ayaNumberToHighlight == -1 || widget.surahIdToHighlight == -1) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final layout = _layout;
      if (!mounted || layout == null || !_scroll.hasClients) return;
      for (final (word, rect) in layout.hitRects) {
        if (word.ayah != widget.ayaNumberToHighlight ||
            word.surahId != widget.surahIdToHighlight) {
          continue;
        }
        _scroll.jumpTo(rect.top.clamp(0, _scroll.position.maxScrollExtent));
        return;
      }
    });
  }

  /// Of the canvas itself, inside what scrolls it.
  BuildContext? _canvas;

  /// Brings the focused word into sight, with the line after it.
  void _revealFocused() {
    if (widget.focusedWord == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final layout = _layout;
      if (!mounted || layout == null) return;
      for (final (word, rect) in layout.hitRects) {
        if (word.location != widget.focusedWord) continue;
        final around = Rect.fromLTRB(
          0,
          math.max(0, rect.top - rect.height),
          layout.size.width,
          math.min(layout.size.height, rect.bottom + rect.height),
        );
        final canvas = _canvas;
        if (canvas == null || !canvas.mounted) return;
        canvas.findRenderObject()?.showOnScreen(
              rect: around,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
        return;
      }
    });
  }

  @override
  void didUpdateWidget(covariant QuranCanvasPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.page, widget.page)) {
      _selectedWord = null;
      _selectedAyah = null;
      _selectedSurah = null;
      _layout = null;
      _indexWords();
    }
    if (oldWidget.ayaNumberToHighlight != widget.ayaNumberToHighlight ||
        oldWidget.surahIdToHighlight != widget.surahIdToHighlight) {
      _revealHighlight();
    }
    if (oldWidget.focusedWord != widget.focusedWord) _revealFocused();
  }

  void _indexWords() {
    _wordsByAyah = {};
    for (final line in widget.page.lines) {
      for (final w in line.words) {
        _wordsByAyah.putIfAbsent((w.surahId, w.ayah), () => []).add(w);
      }
    }
  }

  /// The page, and its layout in [size]. The cache has most often made both.
  (QuranPreparedPage, QuranPageLayout) _prepare(Size size, double pixelRatio) {
    final page = widget.cache.obtain(widget.index, size, pixelRatio)!;
    if (!identical(page, _prepared)) {
      page.users++;
      if (_prepared case final old?) widget.cache.release(old);
      _prepared = page;
    }
    return (page, _layout = page.layoutFor(size, pixelRatio));
  }

  void _onTapUp(TapUpDetails details) {
    final layout = _layout;
    setState(() {
      _selectedWord = null;
      _selectedAyah = null;
      _selectedSurah = null;
    });
    final hit = layout?.wordAt(details.localPosition);
    if (hit != null) widget.onWordClicked?.call(hit, widget.page.pageNumber);
    // Always notify, so the host can clear any external highlight.
    widget.onPageTap?.call();
  }

  void _onLongPress(LongPressStartDetails details) {
    final layout = _layout;
    final hit = layout?.wordAt(details.localPosition);
    if (layout == null || hit == null) return;
    final ayaMode = widget.style.highlightType == QuranConstants.highlightTypeAya;
    setState(() {
      _selectedAyah = ayaMode ? hit.ayah : null;
      _selectedWord = ayaMode ? null : hit;
      _selectedSurah = hit.surahId;
    });
    final local = layout.rectOf(hit) ?? Rect.zero;
    // Where the page's own top left is now, also when it is scrolled.
    final origin = details.globalPosition - details.localPosition;
    widget.onWordLongPressed?.call(
      widget.style.highlightType,
      hit,
      local.shift(origin),
      _selectedAyah,
      _wordsByAyah[(hit.surahId, hit.ayah)] ?? const [],
      widget.page.pageNumber,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      final (page, layout) = _prepare(size, pixelRatio);
      final canvas = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _onTapUp,
        onLongPressStart: _onLongPress,
        child: Builder(builder: (context) {
          _canvas = context;
          return CustomPaint(
            size: layout.size,
            painter: QuranPagePainter(
              page: page,
              layout: layout,
              highlight: QuranPageHighlight(
                selectedWord: _selectedWord,
                selectedAyah: _selectedAyah,
                selectedSurah: _selectedSurah,
                ayaNumberToHighlight: widget.ayaNumberToHighlight,
                surahIdToHighlight: widget.surahIdToHighlight,
                bookmarkedAyaKeys: widget.bookmarkedAyaKeys,
                ranges: widget.highlightedRanges,
                focusedWord: widget.focusedWord,
                focusedWordColor: widget.focusedWordColor,
                hiddenWords: widget.hiddenWords,
                errorWords: widget.errorBackgroundColor == null
                    ? const {}
                    : widget.errorWords,
                errorBackgroundColor: widget.errorBackgroundColor,
              ),
            ),
          );
        }),
      );
      if (widget.style.textSize <= widget.style.baseTextSize) return canvas;
      return SingleChildScrollView(controller: _scroll, child: canvas);
    });
  }
}
