import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../models/quran_models.dart';
import '../quran_constants.dart';
import 'quran_database.dart';
import 'quran_index_builder.dart';
import 'quran_page_builder.dart';
import 'quran_quarters.dart';
import 'quran_riwaya.dart';
import 'quran_storage.dart';

/// Read access to the Quran data. Every screen of the SDK goes through it.
///
/// [version] is one of the [QuranConstants] versions: the two of Hafs share
/// their data, and each other riwaya has its own.
abstract interface class QuranRepository {
  /// The surahs with their ayas, and the juzs: `quran.json` for Hafs, the
  /// riwaya's tables for the others. Cached after the first successful read.
  Future<QuranFileResponseModel> getQuranData({int version = QuranConstants.versionKingFahd1441});

  Future<List<PageEntity>> getPages({int version = QuranConstants.versionKingFahd1441});
  Future<List<WordEntity>> getWords({int version = QuranConstants.versionKingFahd1441});

  /// The 604 pages ready for rendering. Cached after the first successful
  /// build.
  Future<List<QuranPageModel>> getQuranPages({int version = QuranConstants.versionKingFahd1441});

  /// Searches ayas by text. Returns at most 30 results, each with its surah.
  /// Queries shorter than 2 letters return an empty list.
  Future<List<AyaModel>> searchAyas(String query,
      {int version = QuranConstants.versionKingFahd1441});

  /// 30 juz entries, each with the surahs that appear in it.
  Future<List<JuzIndexItem>> getJuzIndexWithSurasInsideJuz(
      {int version = QuranConstants.versionKingFahd1441});

  /// The 240 quarters of the hizbs, in Mushaf order.
  Future<List<QuarterIndexItem>> getQuarters({int version = QuranConstants.versionKingFahd1441});

  /// All 114 surahs as a flat list.
  Future<List<SurahListItem>> getSurahList({int version = QuranConstants.versionKingFahd1441});

  /// Drops the in-memory caches (e.g. after the files were re-downloaded).
  void clearCache();
}

/// Default [QuranRepository] reading the downloaded files from [QuranStorage].
class QuranRepositoryImpl implements QuranRepository {
  QuranRepositoryImpl({required Future<QuranStorage> Function() storage})
      : _storage = storage;

  final Future<QuranStorage> Function() _storage;

  /// By [_cacheKey].
  final _quranData = <String, Future<QuranFileResponseModel>>{};
  final _pages = <String, Future<List<QuranPageModel>>>{};

  /// When the database read into the caches was written: a newer one (a
  /// download of its next version) empties them.
  DateTime? _dbModified;

  static String _cacheKey(Riwaya? riwaya) => riwaya?.key ?? 'hafs';

  Future<QuranStorage> _freshStorage() async {
    final storage = await _storage();
    DateTime? modified;
    try {
      modified = storage.dbFile.lastModifiedSync();
    } on FileSystemException {
      modified = null;
    }
    if (modified != _dbModified) {
      clearCache();
      _dbModified = modified;
    }
    return storage;
  }

  @override
  Future<QuranFileResponseModel> getQuranData({int version = QuranConstants.versionKingFahd1441}) async {
    final storage = await _freshStorage();
    final riwaya = Riwaya.of(version);
    final key = _cacheKey(riwaya);
    return _quranData[key] ??= _loadQuranData(storage, riwaya).then((data) {
      // Do not keep an empty result: the file may just not be there yet.
      if (data.isEmpty) _quranData.remove(key);
      return data;
    });
  }

  Future<QuranFileResponseModel> _loadQuranData(QuranStorage storage, Riwaya? riwaya) async {
    try {
      if (riwaya != null) return await _readRiwayaInIsolate(storage.dbFile.path, riwaya);
      return await _parseQuranJsonInIsolate(storage.jsonFile.path);
    } on Object catch (_) {
      return const QuranFileResponseModel();
    }
  }

  @override
  Future<List<PageEntity>> getPages({int version = QuranConstants.versionKingFahd1441}) async {
    final storage = await _freshStorage();
    return _readPagesInIsolate(storage.dbFile.path, Riwaya.of(version));
  }

  @override
  Future<List<WordEntity>> getWords({int version = QuranConstants.versionKingFahd1441}) async {
    final storage = await _freshStorage();
    return _readWordsInIsolate(storage.dbFile.path, Riwaya.of(version));
  }

  @override
  Future<List<QuranPageModel>> getQuranPages({int version = QuranConstants.versionKingFahd1441}) async {
    final storage = await _freshStorage();
    final riwaya = Riwaya.of(version);
    final key = _cacheKey(riwaya);
    final future = _pages[key] ??= _buildPages(storage, riwaya, version);
    // Do not cache failures, so a retry can succeed.
    future.catchError((Object _) {
      if (identical(_pages[key], future)) _pages.remove(key);
      return const <QuranPageModel>[];
    });
    return future;
  }

  Future<List<QuranPageModel>> _buildPages(
      QuranStorage storage, Riwaya? riwaya, int version) async {
    if (riwaya != null) return _buildRiwayaPagesInIsolate(storage.dbFile.path, riwaya);
    final quranData = await getQuranData(version: version);
    return _buildPagesInIsolate(storage.dbFile.path, quranData);
  }

  @override
  Future<List<AyaModel>> searchAyas(String query,
          {int version = QuranConstants.versionKingFahd1441}) async =>
      searchAyasIn(await getQuranData(version: version), query);

  @override
  Future<List<JuzIndexItem>> getJuzIndexWithSurasInsideJuz(
          {int version = QuranConstants.versionKingFahd1441}) async =>
      buildJuzIndex(await getQuranData(version: version));

  @override
  Future<List<QuarterIndexItem>> getQuarters(
      {int version = QuranConstants.versionKingFahd1441}) async {
    final data = await getQuranData(version: version);
    final riwaya = Riwaya.of(version);
    if (riwaya == null) return buildQuarters(data);
    final storage = await _storage();
    return buildQuarters(data, await _readQuartersInIsolate(storage.dbFile.path, riwaya));
  }

  @override
  Future<List<SurahListItem>> getSurahList(
          {int version = QuranConstants.versionKingFahd1441}) async =>
      buildSurahList(await getQuranData(version: version));

  @override
  void clearCache() {
    _quranData.clear();
    _pages.clear();
  }
}

// The isolate entry points are top-level so the closures only capture their
// plain arguments (never a repository instance holding futures).

Future<QuranFileResponseModel> _parseQuranJsonInIsolate(String path) =>
    Isolate.run(() {
      final json = jsonDecode(File(path).readAsStringSync());
      return QuranFileResponseModel.fromJson(Map<String, dynamic>.from(json as Map));
    });

Future<List<PageEntity>> _readPagesInIsolate(String dbPath, Riwaya? riwaya) =>
    Isolate.run(() => QuranDatabase.readPages(dbPath, riwaya));

Future<List<WordEntity>> _readWordsInIsolate(String dbPath, Riwaya? riwaya) =>
    Isolate.run(() => QuranDatabase.readWords(dbPath, riwaya));

Future<QuranFileResponseModel> _readRiwayaInIsolate(String dbPath, Riwaya riwaya) =>
    Isolate.run(() => QuranDatabase.readRiwaya(dbPath, riwaya));

Future<List<QuarterStart>> _readQuartersInIsolate(String dbPath, Riwaya riwaya) =>
    Isolate.run(() => QuranDatabase.readRiwayaQuarters(dbPath, riwaya));

Future<List<QuranPageModel>> _buildRiwayaPagesInIsolate(String dbPath, Riwaya riwaya) =>
    Isolate.run(() {
      final read = QuranDatabase.readRiwayaPages(dbPath, riwaya);
      return buildQuranPages(quranData: read.data, pages: read.pages, words: read.words);
    });

Future<List<QuranPageModel>> _buildPagesInIsolate(
  String dbPath,
  QuranFileResponseModel quranData,
) =>
    Isolate.run(() => buildQuranPages(
          quranData: quranData,
          pages: QuranDatabase.readPages(dbPath),
          words: QuranDatabase.readWords(dbPath),
        ));

/// Use case facade kept from the Android SDK (`QuranSearchUseCase`). Every
/// method takes the [QuranConstants] version whose data it reads.
class QuranSearchUseCase {
  const QuranSearchUseCase(this._repository);

  final QuranRepository _repository;

  /// Search ayas by text (with or without tashkeel). At most 30 results.
  Future<List<AyaModel>> searchAyas(String query,
          {int version = QuranConstants.versionKingFahd1441}) =>
      _repository.searchAyas(query, version: version);

  /// 30 juz entries, each with the surahs that appear in it.
  Future<List<JuzIndexItem>> getJuzIndex({int version = QuranConstants.versionKingFahd1441}) =>
      _repository.getJuzIndexWithSurasInsideJuz(version: version);

  /// The 240 quarters of the hizbs, in Mushaf order.
  Future<List<QuarterIndexItem>> getQuarters({int version = QuranConstants.versionKingFahd1441}) =>
      _repository.getQuarters(version: version);

  /// All 114 surahs sorted by number.
  Future<List<SurahListItem>> getSurahList({int version = QuranConstants.versionKingFahd1441}) =>
      _repository.getSurahList(version: version);
}
