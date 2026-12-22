import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:quran_lib/quran_lib.dart';

import '../../data/app_models.dart';
import '../../data/app_stores.dart';
import 'quran_reader_config.dart';

/// State of the Quran screen (the Android app's `QuranViewModel`).
class QuranController extends ChangeNotifier {
  QuranController(QuranReaderConfig config)
      : pageToOpen = config.pageToOpen,
        ayaNumberInSuraToHighlight = config.ayaNumberInSuraToHighlight,
        surahIdToHighlight = config.surahIdToHighlight;

  final QuranSearchUseCase _search = QuranLib.search;
  bool _disposed = false;

  int pageToOpen;
  int ayaNumberInSuraToHighlight;
  int surahIdToHighlight;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Moves the Mushaf pager (works even for a page opened before).
  final QuranPageNavigator navigator = QuranPageNavigator();

  void openPage(int page, {int aya = -1, int surahId = -1}) {
    navigator.goToPage(page);
    ayaNumberInSuraToHighlight = aya;
    surahIdToHighlight = surahId;
    _notify();
  }

  void clearExternalHighlight() {
    if (ayaNumberInSuraToHighlight == -1 && surahIdToHighlight == -1) return;
    ayaNumberInSuraToHighlight = -1;
    surahIdToHighlight = -1;
    _notify();
  }

  // ── Bookmarks ───────────────────────────────────────────────────────────
  List<BookmarkModel> bookmarks = const [];

  Future<void> loadBookmarks() async {
    bookmarks = await BookmarkManager.getBookmarks();
    _notify();
  }

  bool isBookmarked(int surahId, int ayah) =>
      bookmarks.any((b) => b.surahId == surahId && b.ayah == ayah);

  Future<void> addBookmark(BookmarkModel bookmark) async {
    await BookmarkManager.saveBookmark(bookmark);
    await loadBookmarks();
  }

  Future<void> removeBookmark(int surahId, int ayah) async {
    await BookmarkManager.removeBookmark(surahId, ayah);
    await loadBookmarks();
  }

  // ── Error words ─────────────────────────────────────────────────────────
  List<WordErrorModel> errorWords = const [];

  Future<void> loadErrorWords() async {
    errorWords = await WordErrorManager.getErrorWords();
    _notify();
  }

  Future<void> addErrorWord(WordErrorModel word) async {
    await WordErrorManager.saveErrorWord(word);
    await loadErrorWords();
  }

  // ── Search ──────────────────────────────────────────────────────────────
  bool isSearchVisible = false;
  String searchQuery = '';
  List<AyaModel> searchResults = const [];
  bool isSearchLoading = false;
  Timer? _debounce;
  int _searchToken = 0;

  void showSearch() {
    isSearchVisible = true;
    _notify();
  }

  void hideSearch() {
    _debounce?.cancel();
    _searchToken++;
    isSearchVisible = false;
    searchQuery = '';
    searchResults = const [];
    isSearchLoading = false;
    _notify();
  }

  /// Debounced (300 ms) search as the user types.
  void onQueryChanged(String query) {
    searchQuery = query;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (searchQuery.trim().length >= 2) {
        _runSearch(searchQuery);
      } else {
        _searchToken++;
        searchResults = const [];
        isSearchLoading = false;
        _notify();
      }
    });
  }

  Future<void> _runSearch(String query) async {
    // A slower earlier search must not overwrite a newer one.
    final token = ++_searchToken;
    isSearchLoading = true;
    _notify();
    List<AyaModel> results;
    try {
      results = await _search.searchAyas(query);
    } on Object {
      results = const [];
    }
    if (token != _searchToken) return;
    searchResults = results;
    isSearchLoading = false;
    _notify();
  }

  // ── Display ─────────────────────────────────────────────────────────────
  double fontScale = 1;
  bool showHeader = true;
  bool showQuarterToast = true;

  void setFontScale(double value) {
    fontScale = value;
    _notify();
  }

  void setShowQuarterToast(bool value) {
    showQuarterToast = value;
    _notify();
  }

  void setShowHeader(bool value) {
    showHeader = value;
    _notify();
  }

  // ── Juz index ───────────────────────────────────────────────────────────
  List<JuzIndexItem> juzIndex = const [];
  List<QuarterIndexItem> quarters = const [];
  int selectedJuzId = 1;

  Future<void> loadIndex() async {
    if (juzIndex.isNotEmpty) return;
    try {
      quarters = await _search.getQuarters();
      juzIndex = await _search.getJuzIndex();
    } on Object {
      juzIndex = const [];
    }
    _notify();
  }

  void selectJuz(int juzId) {
    selectedJuzId = juzId;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    navigator.dispose();
    super.dispose();
  }
}
