import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:quran_lib/quran_lib.dart';
import 'package:share_plus/share_plus.dart';

import '../../app_strings.dart';
import '../../data/app_models.dart';
import '../bookmarks/error_word_bottom_sheet.dart';
import 'quran_controller.dart';
import 'quran_index_bottom_sheet.dart';
import 'quran_reader_config.dart';
import 'search_widgets.dart';

/// The Mushaf screen of the demo app (the Android `QuranActivity`).
class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key, required this.config});

  final QuranReaderConfig config;

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

/// The word / aya currently shown in the long-press menu.
class _Selection {
  _Selection({
    required this.word,
    required this.ayah,
    required this.ayahWords,
    required this.page,
    required this.rect,
  });

  final WordModel word;

  /// Selected aya number in aya mode, null in word mode.
  final int? ayah;
  final List<WordModel> ayahWords;
  final int page;

  /// Word bounds in global coordinates.
  final Rect rect;
}

/// The colour of the daily portion.
const _wardColor = Color(0x4443A047);

class _QuranScreenState extends State<QuranScreen> {
  late final QuranController _controller = QuranController(widget.config);
  final _stackKey = GlobalKey();
  _Selection? _selection;

  QuranReaderConfig get config => widget.config;
  bool get _isAyaMode => config.highlightType == QuranConstants.highlightTypeAya;

  @override
  void initState() {
    super.initState();
    _controller.loadBookmarks();
    _controller.loadErrorWords();
    _controller.loadWard();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ── Selection / menu ───────────────────────────────────────────────────

  String _selectedText(_Selection s) {
    if (_isAyaMode && s.ayah != null) {
      final text = s.ayahWords.map((w) => w.wordText).join(' ');
      final surahName = s.ayahWords.isEmpty ? '' : s.ayahWords.first.surahName;
      return '$text\nسورة $surahName - آية ${s.ayah}';
    }
    return '${s.word.wordText}\nسورة ${s.word.surahName} - آية ${s.word.ayah}';
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
  }

  void _closeMenu() => setState(() => _selection = null);

  Future<void> _copy(_Selection s) async {
    await Clipboard.setData(ClipboardData(text: _selectedText(s)));
    _closeMenu();
  }

  Future<void> _share(_Selection s) async {
    _closeMenu();
    await SharePlus.instance.share(ShareParams(text: _selectedText(s)));
  }

  Future<void> _toggleBookmark(_Selection s) async {
    final surahId = s.word.surahId;
    final ayah = s.ayah ?? s.word.ayah;
    _closeMenu();
    if (_controller.isBookmarked(surahId, ayah)) {
      await _controller.removeBookmark(surahId, ayah);
      _toast('تم حذف المرجعية');
    } else {
      final text = s.ayahWords.map((w) => w.wordText).join(' ');
      await _controller.addBookmark(
        BookmarkModel(
          surahId: surahId,
          ayah: ayah,
          page: s.page,
          surahName: s.word.surahName,
          ayaText: text.trim().isEmpty ? s.word.wordText : text,
        ),
      );
      _toast('تمت إضافة المرجعية');
    }
  }

  Future<void> _markError(_Selection s) async {
    final location = s.word.location;
    _closeMenu();
    if (location == null) return;
    await _controller.addErrorWord(
      WordErrorModel(
        location: location,
        wordText: s.word.wordText,
        surahId: s.word.surahId,
        surahName: s.word.surahName,
        ayah: s.word.ayah,
        page: s.page,
      ),
    );
    _toast('تم تحديد خطأ حفظ');
  }

  void _hideWord(_Selection s) {
    _closeMenu();
    if (s.word.location case final location?) _controller.hideWords([location]);
  }

  void _hideAya(_Selection s) {
    _closeMenu();
    // The aya's number stays, to show where the aya is.
    _controller.hideWords([
      for (final w in s.ayahWords)
        if (!w.isAyahNumber && w.location != null) w.location!,
    ]);
  }

  void _showAll() {
    _closeMenu();
    _controller.showAllWords();
  }

  void _focusWord(_Selection s) {
    _closeMenu();
    _controller.toggleFocus(s.word.location);
  }

  Future<void> _wardStart(_Selection s) async {
    _closeMenu();
    await _controller.startWard(s.word.surahId, s.ayah ?? s.word.ayah);
  }

  Future<void> _wardEnd(_Selection s) async {
    _closeMenu();
    if (!await _controller.endWard(s.word.surahId, s.ayah ?? s.word.ayah)) {
      _toast('نهاية الورد لازم تكون بعد بدايته');
    }
  }

  Future<void> _wardClear() async {
    _closeMenu();
    await _controller.clearWard();
  }

  void _onWordLongPressed(
    int highlightType,
    WordModel word,
    Rect rect,
    int? ayah,
    List<WordModel> ayahWords,
    int page,
  ) {
    // Clear any search-result highlight so the new selection shows.
    _controller.clearExternalHighlight();
    setState(
      () => _selection = _Selection(
        word: word,
        ayah: ayah,
        ayahWords: ayahWords,
        page: page,
        rect: rect,
      ),
    );
  }

  void _onWordClicked(WordModel word, int page) {
    _controller.clearExternalHighlight();
    if (_selection != null) _closeMenu();
    // A tap on the empty place of a hidden word shows it again.
    if (word.location case final location? when _controller.showWord(location)) {
      return;
    }
    final error = _controller.errorWords.where((e) => e.location == word.location).firstOrNull;
    if (error != null) {
      showErrorWordBottomSheet(context, error);
    } else {
      _toast('تم الضغط على كلمة: ${word.wordText} سورة ${word.surahName} - آية ${word.ayah}');
    }
  }

  void _openDisplay() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: config.bgColor,
    builder: (_) => _DisplaySheet(controller: _controller, fontColor: config.fontColor),
  );

  Future<void> _openIndex() async {
    _controller.loadIndex();
    final page = await showQuranIndexBottomSheet(
      context,
      controller: _controller,
      fontColor: config.fontColor,
      bgColor: config.bgColor,
    );
    if (page != null) _controller.openPage(page);
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final fontColor = config.fontColor;
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => PopScope(
        canPop: !_controller.isSearchVisible,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _controller.hideSearch();
        },
        child: Scaffold(
          backgroundColor: config.bgColor,
          body: SafeArea(
            child: Column(
              children: [
                if (_controller.isSearchVisible)
                  QuranSearchBar(
                    onQueryChange: _controller.onQueryChanged,
                    onClose: _controller.hideSearch,
                    fontColor: fontColor,
                  )
                else
                  _AppBar(
                    fontColor: fontColor,
                    title: AppStrings.of(context).quran,
                    onDisplay: _openDisplay,
                    onIndex: _openIndex,
                    onSearch: _controller.showSearch,
                  ),
                Expanded(
                  child: Stack(
                    key: _stackKey,
                    children: [
                      Positioned.fill(
                        child: QuranPageCanvasModeScreen(
                          // An LTR app needs the reversed pager to keep Mushaf order.
                          isReversePager: isLtr,
                          quranPagesVersion: config.quranPagesVersion,
                          pageBackground: config.bgColor,
                          fontColor: fontColor,
                          suraHeaderColor: config.surahHeaderColor,
                          suraFrame: config.suraFrame,
                          pageBorder: config.pageBorder,
                          pageBorderColor: config.pageBorderColor,
                          highlightedRanges: [
                            if (_controller.ward case final ward?)
                              QuranAyaRange(
                                ward.fromSurah,
                                ward.fromAya,
                                ward.toSurah,
                                ward.toAya,
                                _wardColor,
                              ),
                          ],
                          hiddenWordLocations: _controller.hiddenWords,
                          focusedWordLocation: _controller.focusedWord,
                          focusedWordColor: config.highlightColor,
                          suraNameColor: config.surahTitleColor,
                          highlightColor: config.highlightColor,
                          ayahNumberColor: config.ayahNumberColor,
                          highlightType: config.highlightType,
                          isSurahClickable: config.isEnableSuraClick,
                          isJuzClickable: config.isEnableJuzClick,
                          isFontBold: config.isBoldFont,
                          fontScale: _controller.fontScale,
                          showHeader: _controller.showHeader,
                          showQuarterToast: _controller.showQuarterToast,
                          headerColor: fontColor.withValues(alpha: 0.6),
                          loadingBuilder: (context, progress) => Center(
                            child: CircularProgressIndicator(value: progress, color: fontColor),
                          ),
                          pageToOpen: _controller.pageToOpen,
                          navigator: _controller.navigator,
                          ayaNumberInSuraToHighlight: _controller.ayaNumberInSuraToHighlight,
                          surahIdToHighlight: _controller.surahIdToHighlight,
                          bookmarkedAyas: [
                            for (final b in _controller.bookmarks) (b.surahId, b.ayah),
                          ],
                          bookmarkHighlightColor: config.bookmarkHighlightColor,
                          errorWordLocations: {for (final e in _controller.errorWords) e.location},
                          errorHighlightColor: config.errorHighlightColor,
                          onWordLongPressed: _onWordLongPressed,
                          onWordClicked: _onWordClicked,
                          onPageTap: _controller.clearExternalHighlight,
                        ),
                      ),
                      if (_selection != null) ..._buildMenu(_selection!),
                      if (_controller.isSearchVisible &&
                          (_controller.searchResults.isNotEmpty || _controller.isSearchLoading))
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: SearchResultsDropdown(
                            results: _controller.searchResults,
                            isLoading: _controller.isSearchLoading,
                            fontColor: fontColor,
                            bgColor: config.bgColor,
                            onItemClick: (aya) {
                              _controller.openPage(
                                aya.page ?? 1,
                                aya: aya.aya ?? -1,
                                surahId: aya.surah?.id ?? -1,
                              );
                              _controller.hideSearch();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMenu(_Selection selection) {
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final topLeft = stackBox?.globalToLocal(selection.rect.topLeft) ?? selection.rect.topLeft;
    final localRect = topLeft & selection.rect.size;
    final isBookmarked = _controller.isBookmarked(
      selection.word.surahId,
      selection.ayah ?? selection.word.ayah,
    );
    return [
      // Tap outside the menu closes it.
      Positioned.fill(
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _closeMenu),
      ),
      Positioned.fill(
        child: CustomSingleChildLayout(
          delegate: WordMenuPositionDelegate(wordRect: localRect),
          child: QuranContextMenu(
            isBookmarked: isBookmarked,
            isWordMode: !_isAyaMode,
            isFocused: selection.word.location == _controller.focusedWord,
            hasHidden: _controller.hiddenWords.isNotEmpty,
            hasWard: _controller.ward != null,
            onFocusWord: () => _focusWord(selection),
            onHideWord: () => _hideWord(selection),
            onHideAya: () => _hideAya(selection),
            onShowAll: _showAll,
            onWardStart: () => _wardStart(selection),
            onWardEnd: () => _wardEnd(selection),
            onWardClear: _wardClear,
            onCopy: () => _copy(selection),
            onShare: () => _share(selection),
            onBookmark: () => _toggleBookmark(selection),
            onMarkError: () => _markError(selection),
          ),
        ),
      ),
    ];
  }
}

class _AppBar extends StatelessWidget {
  const _AppBar({
    required this.fontColor,
    required this.title,
    required this.onDisplay,
    required this.onIndex,
    required this.onSearch,
  });

  final Color fontColor;
  final String title;
  final VoidCallback onDisplay;
  final VoidCallback onIndex;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.adaptive.arrow_back, color: fontColor),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Text(title, style: TextStyle(color: fontColor, fontSize: 16)),
          const Spacer(),
          IconButton(
            tooltip: AppStrings.of(context).display,
            icon: Icon(Icons.text_fields, color: fontColor),
            onPressed: onDisplay,
          ),
          IconButton(
            tooltip: 'Quran Index',
            icon: Icon(Icons.list, color: fontColor),
            onPressed: onIndex,
          ),
          IconButton(
            tooltip: 'Search',
            icon: Icon(Icons.search, color: fontColor),
            onPressed: onSearch,
          ),
        ],
      ),
    );
  }
}

/// Font size and the line above the page.
class _DisplaySheet extends StatelessWidget {
  const _DisplaySheet({required this.controller, required this.fontColor});

  final QuranController controller;
  final Color fontColor;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final style = TextStyle(color: fontColor, fontSize: 16);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${strings.fontSize}: ${controller.fontScale}×', style: style),
              Slider(
                value: controller.fontScale,
                min: 1,
                max: 2,
                divisions: 4,
                onChanged: controller.setFontScale,
              ),
              Row(
                children: [
                  Expanded(child: Text(strings.juzAndSuraNames, style: style)),
                  Switch(value: controller.showHeader, onChanged: controller.setShowHeader),
                ],
              ),
              Row(
                children: [
                  Expanded(child: Text(strings.quarterToast, style: style)),
                  Switch(
                    value: controller.showQuarterToast,
                    onChanged: controller.setShowQuarterToast,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Long-press menu: focus, hide or show words, listen (placeholder), copy,
/// share, bookmark, the daily portion, mark error.
class QuranContextMenu extends StatelessWidget {
  const QuranContextMenu({
    super.key,
    required this.isBookmarked,
    required this.isWordMode,
    required this.isFocused,
    required this.hasHidden,
    required this.hasWard,
    required this.onFocusWord,
    required this.onHideWord,
    required this.onHideAya,
    required this.onShowAll,
    required this.onWardStart,
    required this.onWardEnd,
    required this.onWardClear,
    required this.onCopy,
    required this.onShare,
    required this.onBookmark,
    required this.onMarkError,
  });

  final bool isBookmarked;
  final bool isWordMode;
  final bool isFocused;
  final bool hasHidden;
  final bool hasWard;
  final VoidCallback onFocusWord;
  final VoidCallback onHideWord;
  final VoidCallback onHideAya;
  final VoidCallback onShowAll;
  final VoidCallback onWardStart;
  final VoidCallback onWardEnd;
  final VoidCallback onWardClear;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onBookmark;
  final VoidCallback onMarkError;

  @override
  Widget build(BuildContext context) {
    Widget item(String text, VoidCallback? onTap, {Color color = Colors.black}) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Text(text, style: TextStyle(color: color)),
      ),
    );
    const divider = Divider(height: 1, color: Color(0xFFEEEEEE));
    return Material(
      color: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0xFFD3D3D3)),
      ),
      clipBehavior: Clip.antiAlias,
      // It scrolls rather than leave the screen.
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: SingleChildScrollView(
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                item(isFocused ? 'إلغاء تظليل الكلمة' : 'تظليل الكلمة', onFocusWord),
                divider,
                item('إخفاء الكلمة', onHideWord),
                divider,
                if (!isWordMode) ...[item('إخفاء الآية', onHideAya), divider],
                if (hasHidden) ...[item('إظهار كل الكلمات', onShowAll), divider],
                item('استماع للآية', () {}),
                divider,
                item('نسخ', onCopy),
                divider,
                item('مشاركة', onShare),
                divider,
                item(
                  isBookmarked ? 'إزالة من المرجعيات' : 'إضافة للمرجعيات',
                  onBookmark,
                  color: isBookmarked ? const Color(0xFFE57373) : Colors.black,
                ),
                divider,
                item('بداية الورد', onWardStart),
                divider,
                item('نهاية الورد', onWardEnd),
                if (hasWard) ...[divider, item('إلغاء الورد', onWardClear)],
                if (isWordMode) ...[
                  divider,
                  item('تحديد خطأ', onMarkError, color: const Color(0xFFE53935)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
