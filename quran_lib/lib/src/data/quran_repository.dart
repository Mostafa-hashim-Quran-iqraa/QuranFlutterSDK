import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../models/quran_models.dart';
import 'quran_database.dart';
import 'quran_index_builder.dart';
import 'quran_page_builder.dart';
import 'quran_quarters.dart';
import 'quran_storage.dart';

/// Read access to the Quran data. Every screen of the SDK goes through it.
abstract interface class QuranRepository {
  /// Parsed `quran.json`. Cached after the first successful read.
  Future<QuranFileResponseModel> getQuranData();

  Future<List<PageEntity>> getPages();
  Future<List<WordEntity>> getWords();

  /// The 604 pages ready for rendering. Cached after the first successful
  /// build.
  Future<List<QuranPageModel>> getQuranPages();

  /// Searches ayas by text. Returns at most 30 results, each with its surah.
  /// Queries shorter than 2 letters return an empty list.
  Future<List<AyaModel>> searchAyas(String query);

  /// 30 juz entries, each with the surahs that appear in it.
  Future<List<JuzIndexItem>> getJuzIndexWithSurasInsideJuz();

  /// All 114 surahs as a flat list.
  Future<List<SurahListItem>> getSurahList();

  /// Drops the in-memory caches (e.g. after the files were re-downloaded).
  void clearCache();
}

/// Default [QuranRepository] reading the downloaded files from [QuranStorage].
class QuranRepositoryImpl implements QuranRepository {
  QuranRepositoryImpl({required Future<QuranStorage> Function() storage})
      : _storage = storage;

  final Future<QuranStorage> Function() _storage;

  Future<QuranFileResponseModel>? _quranData;
  Future<List<QuranPageModel>>? _pages;

  @override
  Future<QuranFileResponseModel> getQuranData() {
    return _quranData ??= _loadQuranData().then((data) {
      // Do not keep an empty result: the file may just not be there yet.
      if (data.isEmpty) _quranData = null;
      return data;
    });
  }

  Future<QuranFileResponseModel> _loadQuranData() async {
    final storage = await _storage();
    try {
      return await _parseQuranJsonInIsolate(storage.jsonFile.path);
    } on Object catch (_) {
      return const QuranFileResponseModel();
    }
  }

  @override
  Future<List<PageEntity>> getPages() async {
    final storage = await _storage();
    return _readPagesInIsolate(storage.dbFile.path);
  }

  @override
  Future<List<WordEntity>> getWords() async {
    final storage = await _storage();
    return _readWordsInIsolate(storage.dbFile.path);
  }

  @override
  Future<List<QuranPageModel>> getQuranPages() {
    final future = _pages ??= _buildPages();
    // Do not cache failures, so a retry can succeed.
    future.catchError((Object _) {
      _pages = null;
      return const <QuranPageModel>[];
    });
    return future;
  }

  Future<List<QuranPageModel>> _buildPages() async {
    final storage = await _storage();
    final quranData = await getQuranData();
    return _buildPagesInIsolate(storage.dbFile.path, quranData);
  }

  @override
  Future<List<AyaModel>> searchAyas(String query) async =>
      searchAyasIn(await getQuranData(), query);

  @override
  Future<List<JuzIndexItem>> getJuzIndexWithSurasInsideJuz() async =>
      buildJuzIndex(await getQuranData());

  @override
  Future<List<SurahListItem>> getSurahList() async =>
      buildSurahList(await getQuranData());

  @override
  void clearCache() {
    _quranData = null;
    _pages = null;
  }
}

// The isolate entry points are top-level so the closures only capture their
// plain arguments (never a repository instance holding futures).

Future<QuranFileResponseModel> _parseQuranJsonInIsolate(String path) =>
    Isolate.run(() {
      final json = jsonDecode(File(path).readAsStringSync());
      return QuranFileResponseModel.fromJson(Map<String, dynamic>.from(json as Map));
    });

Future<List<PageEntity>> _readPagesInIsolate(String dbPath) =>
    Isolate.run(() => QuranDatabase.readPages(dbPath));

Future<List<WordEntity>> _readWordsInIsolate(String dbPath) =>
    Isolate.run(() => QuranDatabase.readWords(dbPath));

Future<List<QuranPageModel>> _buildPagesInIsolate(
  String dbPath,
  QuranFileResponseModel quranData,
) =>
    Isolate.run(() => buildQuranPages(
          quranData: quranData,
          pages: QuranDatabase.readPages(dbPath),
          words: QuranDatabase.readWords(dbPath),
        ));

/// Use case facade kept from the Android SDK (`QuranSearchUseCase`).
class QuranSearchUseCase {
  const QuranSearchUseCase(this._repository);

  final QuranRepository _repository;

  /// Search ayas by text (with or without tashkeel). At most 30 results.
  Future<List<AyaModel>> searchAyas(String query) =>
      _repository.searchAyas(query);

  /// 30 juz entries, each with the surahs that appear in it.
  Future<List<JuzIndexItem>> getJuzIndex() =>
      _repository.getJuzIndexWithSurasInsideJuz();

  /// The 240 quarters of the hizbs, in Mushaf order.
  Future<List<QuarterIndexItem>> getQuarters() async =>
      buildQuarters(await _repository.getQuranData());

  /// All 114 surahs sorted by number.
  Future<List<SurahListItem>> getSurahList() => _repository.getSurahList();
}
