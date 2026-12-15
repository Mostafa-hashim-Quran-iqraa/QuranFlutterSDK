import 'package:flutter/foundation.dart';

/// Lets the host move a Mushaf pager to any page, even one it opened before
/// (`pageToOpen` only reacts when its value changes).
///
/// ```dart
/// final navigator = QuranPageNavigator();
/// QuranPageCanvasModeScreen(navigator: navigator, ...);
/// navigator.goToPage(50);
/// ```
class QuranPageNavigator extends ChangeNotifier {
  int? _requestedPage;
  int _currentPage = 1;

  /// The last page passed to [goToPage].
  int? get requestedPage => _requestedPage;

  /// The page shown by the attached pager (1-based).
  int get currentPage => _currentPage;

  /// Animates the attached pager to [page] (1–604).
  void goToPage(int page) {
    _requestedPage = page;
    notifyListeners();
  }

  /// Called by the pager; not meant for hosts.
  void reportCurrentPage(int page) => _currentPage = page;
}
