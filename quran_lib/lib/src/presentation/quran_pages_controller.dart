import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/quran_repository.dart';
import '../data/quran_riwaya.dart';
import '../data/quran_storage.dart';
import '../models/quran_models.dart';
import '../quran_constants.dart';
import '../quran_lib_config.dart';

/// Font family of the bundled surah-name ligature font.
const surahNameFontFamily = 'SurahNameV4';
const quranLibPackage = 'quran_lib';

/// The family of [riwaya]'s font, as a [TextStyle] without a package names it.
String riwayaFontFamily(Riwaya riwaya) => 'packages/$quranLibPackage/${riwaya.fontFamily}';

/// Loads the pages and the per-page fonts for the Mushaf screens
/// (the Android `QuranViewModel`).
class QuranPagesController extends ChangeNotifier {
  QuranPagesController({
    QuranRepository? repository,
    Future<QuranStorage> Function()? storage,
  })  : _repository = repository ?? QuranLib.repository,
        _storage = storage ?? QuranLib.storage;

  final QuranRepository _repository;
  final Future<QuranStorage> Function() _storage;

  bool _isLoading = true;
  bool _hasError = false;
  bool _isLoaded = false;
  bool _disposed = false;
  List<QuranPageModel> _pages = const [];
  int _version = QuranConstants.versionKingFahd1441;
  int _loadToken = 0;

  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isDataLoaded => _isLoaded;
  List<QuranPageModel> get pages => _pages;
  int get pagesVersion => _version;

  /// Null for Hafs.
  Riwaya? get riwaya => Riwaya.of(_version);

  /// Header + basmala images, decoded once.
  ui.Image? suraHeaderImage;
  ui.Image? basmalaImage;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Loads the pages for [versionNumber].
  Future<void> load(int versionNumber) async {
    final token = ++_loadToken;
    _version = versionNumber;
    _isLoading = true;
    _hasError = false;
    _isLoaded = false;
    _notify();
    try {
      final results = await Future.wait<Object?>([
        _repository.getQuranPages(version: versionNumber),
        _QuranImages.header(),
        _QuranImages.basmala(),
      ]);
      if (token != _loadToken) return;
      _pages = results[0]! as List<QuranPageModel>;
      suraHeaderImage = results[1] as ui.Image?;
      basmalaImage = results[2] as ui.Image?;
      if (_pages.isEmpty) throw StateError('No pages');
      _isLoading = false;
      _isLoaded = true;
      _notify();
      preloadFontsAround(1, range: 5);
    } on Object catch (e, st) {
      if (token != _loadToken) return;
      debugPrint('QuranPagesController: failed to load pages: $e\n$st');
      _isLoading = false;
      _hasError = true;
      _notify();
    }
  }

  // ── Fonts ──────────────────────────────────────────────────────────────

  /// Font family of [page] when its font is registered, otherwise null (the
  /// font then starts loading and listeners are notified once it is ready).
  String? fontFamilyForPage(int page) {
    // A riwaya has one font for all its pages, in the library itself.
    if (riwaya case final riwaya?) return riwayaFontFamily(riwaya);
    final family = _QuranFontRegistry.familyFor(_version, page);
    if (_QuranFontRegistry.isLoaded(family)) return family;
    _loadFont(page);
    return null;
  }

  /// Loads the fonts of the pages around [currentPage].
  void preloadFontsAround(int currentPage, {int range = 5}) {
    final start = (currentPage - range).clamp(1, QuranConstants.totalPages);
    final end = (currentPage + range).clamp(1, QuranConstants.totalPages);
    for (var page = start; page <= end; page++) {
      _loadFont(page);
    }
  }

  void _loadFont(int page) {
    final version = _version;
    if (Riwaya.of(version) != null) return;
    final family = _QuranFontRegistry.familyFor(version, page);
    if (_QuranFontRegistry.isLoaded(family)) return;
    _QuranFontRegistry.load(family, () async {
      final storage = await _storage();
      final file = storage.pageFontFile(version, page);
      if (file == null) throw StateError('Missing font for page $page');
      return ByteData.sublistView(await file.readAsBytes());
    }).then((_) => _notify(), onError: (Object e) {
      debugPrint('QuranPagesController: font of page $page failed: $e');
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Fonts registered with the engine cannot be unregistered, so the registry is
/// global: a page font is loaded at most once per app run.
abstract final class _QuranFontRegistry {
  static final Set<String> _loaded = HashSet();
  static final Map<String, Future<void>> _loading = {};

  static String familyFor(int version, int page) => 'QuranLibV${version}P$page';

  static bool isLoaded(String family) => _loaded.contains(family);

  static Future<void> load(String family, Future<ByteData> Function() bytes) {
    if (_loaded.contains(family)) return Future.value();
    return _loading[family] ??= () async {
      try {
        final loader = FontLoader(family)..addFont(bytes());
        await loader.load();
        _loaded.add(family);
      } finally {
        _loading.remove(family);
      }
    }();
  }
}

abstract final class _QuranImages {
  static Future<ui.Image?>? _header;
  static Future<ui.Image?>? _basmala;

  static Future<ui.Image?> header() =>
      _header ??= _load('packages/$quranLibPackage/assets/images/surah_title.png');

  static Future<ui.Image?> basmala() =>
      _basmala ??= _load('packages/$quranLibPackage/assets/images/basmala.png');

  static Future<ui.Image?> _load(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
