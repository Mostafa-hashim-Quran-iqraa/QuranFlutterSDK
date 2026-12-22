import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/quran_models.dart';
import '../../quran_constants.dart';
import '../../util/arabic_utils.dart';
import '../canvas/quran_page_painter.dart' show quranBoldStrokePaint, quranGlyphParts, quranPartGap;
import '../quran_colors.dart';
import '../quran_data_guard.dart';
import '../quran_lib_strings.dart';
import '../quran_pages_controller.dart';
import '../widgets/quran_quarter_toast.dart';
import '../widgets/quran_status_views.dart';

/// Mushaf pager built from text widgets (the Android `QuranPageTextModeScreen`).
///
/// Every word is its own widget; long-press selects a word or an aya and shows
/// a Copy / Share menu. [QuranPageCanvasModeScreen] is the faster, more exact
/// renderer; this mode is kept for parity with the Android SDK.
class QuranPageTextModeScreen extends StatefulWidget {
  const QuranPageTextModeScreen({
    super.key,
    this.quranPagesVersion = QuranConstants.versionKingFahd1441,
    this.isReversePager = false,
    this.pageBackground = QuranColors.white,
    this.fontColor = QuranColors.black,
    this.showHeader = true,
    this.headerColor,
    this.showQuarterToast = false,
    this.suraHeaderColor = QuranColors.greenDark,
    this.suraNameColor = QuranColors.greenDark,
    this.ayahNumberColor = QuranColors.redLight,
    this.highlightColor = QuranColors.colorPrimaryMoreLight,
    this.isAyaHighlight = false,
    this.isSurahClickable = false,
    this.isJuzClickable = false,
    this.isFontBold = false,
    this.pageToOpen = 0,
    this.onClickJuzName,
    this.onClickSurahName,
    this.onPageChanged,
    this.onShare,
    this.loadingBuilder,
    this.errorBuilder,
  });

  final int quranPagesVersion;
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

  final Color suraHeaderColor;
  final Color suraNameColor;
  final Color ayahNumberColor;
  final Color highlightColor;

  /// Long-press selects the whole aya instead of one word.
  final bool isAyaHighlight;
  final bool isSurahClickable;
  final bool isJuzClickable;
  final bool isFontBold;
  final int pageToOpen;
  final ValueChanged<ChapterModel>? onClickJuzName;
  final ValueChanged<SurahModel>? onClickSurahName;
  final ValueChanged<int>? onPageChanged;

  /// Called by the menu's Share item with the selected text. The item is
  /// hidden when null.
  final ValueChanged<String>? onShare;

  /// Replace the SDK's own progress and error screens.
  final QuranLoadingBuilder? loadingBuilder;
  final QuranErrorBuilder? errorBuilder;

  @override
  State<QuranPageTextModeScreen> createState() => _QuranPageTextModeScreenState();
}

class _QuranPageTextModeScreenState extends State<QuranPageTextModeScreen> {
  @override
  Widget build(BuildContext context) => QuranDataGuard(
        versionNumber: widget.quranPagesVersion,
        loadingBuilder: widget.loadingBuilder,
        errorBuilder: widget.errorBuilder,
        child: _TextPager(config: widget),
      );
}

class _TextPager extends StatefulWidget {
  const _TextPager({required this.config});
  final QuranPageTextModeScreen config;

  @override
  State<_TextPager> createState() => _TextPagerState();
}

class _TextPagerState extends State<_TextPager> {
  final _controller = QuranPagesController();
  late PageController _pageController;
  int _currentPage = 0;
  final _visiblePage = ValueNotifier(0);

  QuranPageTextModeScreen get config => widget.config;

  @override
  void initState() {
    super.initState();
    _currentPage = config.pageToOpen.clamp(1, QuranConstants.totalPages) - 1;
    _visiblePage.value = _currentPage + 1;
    _pageController = PageController(initialPage: _currentPage);
    _controller.load(config.quranPagesVersion);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) config.onPageChanged?.call(_currentPage + 1);
    });
  }

  @override
  void didUpdateWidget(covariant _TextPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config.quranPagesVersion != config.quranPagesVersion) {
      _controller.load(config.quranPagesVersion);
    }
    if (oldWidget.config.pageToOpen != config.pageToOpen && config.pageToOpen > 0) {
      final target = config.pageToOpen.clamp(1, QuranConstants.totalPages) - 1;
      _controller.preloadFontsAround(config.pageToOpen, range: 1);
      if (target != _currentPage && _pageController.hasClients) {
        _pageController.animateToPage(target,
            duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _visiblePage.dispose();
    _controller.dispose();
    super.dispose();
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
          return QuranQuarterToast(
            enabled: config.showQuarterToast,
            page: _visiblePage,
            background: config.fontColor,
            foreground: config.pageBackground,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PageView.builder(
                controller: _pageController,
                reverse: config.isReversePager,
                itemCount: QuranConstants.totalPages,
                onPageChanged: (index) {
                  _currentPage = index;
                  _visiblePage.value = index + 1;
                  _controller.preloadFontsAround(index + 1, range: 3);
                  config.onPageChanged?.call(index + 1);
                },
                itemBuilder: (context, index) {
                  if (index >= _controller.pages.length) return const SizedBox.expand();
                  final page = _controller.pages[index];
                  final family = _controller.fontFamilyForPage(page.pageNumber);
                  final numberStyle = TextStyle(color: config.fontColor, fontSize: 14);
                  final headerStyle =
                      numberStyle.copyWith(color: config.headerColor ?? config.fontColor);
                  return Column(
                    children: [
                      if (config.showHeader) Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _clickableText(page.chapterModel.nameAr ?? '', headerStyle,
                                config.isJuzClickable,
                                () => config.onClickJuzName?.call(page.chapterModel)),
                            _clickableText(page.surahModel.nameAr ?? '', headerStyle,
                                config.isSurahClickable,
                                () => config.onClickSurahName?.call(page.surahModel)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: family == null
                            ? Center(
                                child: SizedBox.square(
                                  dimension: 32,
                                  child: CircularProgressIndicator(
                                      color: config.suraHeaderColor, strokeWidth: 2),
                                ),
                              )
                            : _TextPage(
                                key: ValueKey(page.pageNumber),
                                page: page,
                                fontFamily: family,
                                config: config,
                              ),
                      ),
                      Text(toArabicNumber(page.pageNumber), style: numberStyle),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _clickableText(String text, TextStyle style, bool clickable, VoidCallback onTap) =>
      GestureDetector(
        onTap: clickable ? onTap : null,
        child: Text(text,
            style: style.copyWith(
                decoration: clickable ? TextDecoration.underline : null,
                decorationColor: style.color)),
      );
}

class _TextPage extends StatefulWidget {
  const _TextPage({
    super.key,
    required this.page,
    required this.fontFamily,
    required this.config,
  });

  final QuranPageModel page;
  final String fontFamily;
  final QuranPageTextModeScreen config;

  @override
  State<_TextPage> createState() => _TextPageState();
}

class _TextPageState extends State<_TextPage> {
  WordModel? _selectedWord;
  int? _selectedAyah;
  int? _selectedSurah;

  bool _isSelected(WordModel w) {
    if (widget.config.isAyaHighlight) {
      return _selectedAyah != null && w.ayah == _selectedAyah && w.surahId == _selectedSurah;
    }
    return _selectedWord?.id == w.id;
  }

  void _clear() => setState(() {
        _selectedWord = null;
        _selectedAyah = null;
        _selectedSurah = null;
      });

  String _selectedText() {
    if (widget.config.isAyaHighlight && _selectedAyah != null) {
      final words = [
        for (final line in widget.page.lines)
          for (final w in line.words)
            if (w.ayah == _selectedAyah && w.surahId == _selectedSurah) w,
      ];
      // The aya-number pseudo-word would break exact-text search: drop it.
      final text = words.where((w) => !w.isAyahNumber).map((w) => w.wordText).join(' ');
      final surahName = words.isEmpty ? '' : words.first.surahName;
      return '$text\nسورة $surahName - آية $_selectedAyah';
    }
    final w = _selectedWord;
    return w == null ? '' : '${w.wordText}\nسورة ${w.surahName} - آية ${w.ayah}';
  }

  Future<void> _onLongPress(WordModel word, LongPressStartDetails details) async {
    setState(() {
      if (widget.config.isAyaHighlight) {
        _selectedAyah = word.ayah;
        _selectedWord = null;
      } else {
        _selectedWord = word;
        _selectedAyah = null;
      }
      _selectedSurah = word.surahId;
    });
    final strings = QuranLibStrings.of(context);
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final pos = details.globalPosition;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
          Rect.fromLTWH(pos.dx, pos.dy, 1, 1), Offset.zero & overlay.size),
      items: [
        PopupMenuItem(value: 'copy', child: Text(strings.copy)),
        if (widget.config.onShare != null)
          PopupMenuItem(value: 'share', child: Text(strings.share)),
      ],
    );
    final text = _selectedText();
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: text));
    } else if (action == 'share') {
      widget.config.onShare?.call(text);
    }
    if (mounted) _clear();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final fontSize = MediaQuery.sizeOf(context).width * 0.055;
    Widget wordText(WordModel word, Color color) {
      Widget text(TextStyle style) {
        final parts = [
          for (final part in quranGlyphParts(word)) Text(part, style: style),
        ];
        if (parts.length == 1) return parts.single;
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: fontSize * quranPartGap,
          children: parts,
        );
      }

      final style = TextStyle(
          fontFamily: widget.fontFamily, fontSize: fontSize, height: 1.2);
      final fill = text(style.copyWith(color: color));
      if (!config.isFontBold) return fill;
      return Stack(children: [
        fill,
        text(style.copyWith(foreground: quranBoldStrokePaint(color, fontSize))),
      ]);
    }

    return LayoutBuilder(builder: (context, constraints) {
      final lineHeight = constraints.maxHeight / QuranConstants.linesPerPage;
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final line in widget.page.lines)
                SizedBox(
                  height: lineHeight,
                  width: double.infinity,
                  child: switch (line.lineType) {
                    LineModel.lineTypeSurahName => Stack(
                        alignment: Alignment.center,
                        children: [
                          Image.asset(
                            'assets/images/surah_title.png',
                            package: quranLibPackage,
                            color: config.suraHeaderColor,
                            colorBlendMode: BlendMode.srcIn,
                          ),
                          Text(
                            line.surahLigature,
                            style: TextStyle(
                              fontFamily: surahNameFontFamily,
                              package: quranLibPackage,
                              fontSize: 30,
                              color: config.suraNameColor,
                            ),
                          ),
                        ],
                      ),
                    LineModel.lineTypeBasmalah => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 95),
                        child: Image.asset(
                          'assets/images/basmala.png',
                          package: quranLibPackage,
                          color: config.fontColor,
                          colorBlendMode: BlendMode.srcIn,
                        ),
                      ),
                    _ => FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minWidth: constraints.maxWidth - 30),
                          child: Row(
                            mainAxisAlignment: line.isCentered || line.words.length == 1
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.spaceBetween,
                            children: [
                              for (final word in line.words)
                                GestureDetector(
                                  onTap: _clear,
                                  onLongPressStart: (d) => _onLongPress(word, d),
                                  child: Container(
                                    color: _isSelected(word) ? config.highlightColor : null,
                                    child: wordText(
                                      word,
                                      word.isAyahNumber
                                          ? config.ayahNumberColor
                                          : config.fontColor,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  },
                ),
            ],
          ),
        ),
      );
    });
  }
}
