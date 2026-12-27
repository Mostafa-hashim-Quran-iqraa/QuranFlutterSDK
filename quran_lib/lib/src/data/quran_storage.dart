import 'dart:io';

import 'package:path/path.dart' as p;

import '../quran_constants.dart';
import 'quran_database.dart';
import 'quran_riwaya.dart';

/// Where the runtime-downloaded Quran assets live.
///
/// ```
/// <root>/databases/quran.db
/// <root>/quran/quran.json
/// <root>/fonts/1441normal/...   (p1.ttf … p604.ttf, possibly one folder deeper)
/// <root>/fonts/1441colored/...
/// <root>/.quran_fonts_ready_<version>   (written after fonts are extracted)
/// <root>/.quran_db_version             (the [dbVersion] of quran.db)
/// <root>/cache/                        (temporary zip downloads)
/// ```
class QuranStorage {
  QuranStorage(this.rootPath);

  final String rootPath;

  static const dbFileName = 'quran.db';
  static const jsonFileName = 'quran.json';

  /// Of the database the library reads. One that is older is downloaded
  /// again; 2 brought the riwayat other than Hafs.
  static const dbVersion = 2;

  Directory get databaseDir => Directory(p.join(rootPath, 'databases'));
  File get dbFile => File(p.join(databaseDir.path, dbFileName));

  /// Holds the [dbVersion] of the downloaded database.
  File get dbVersionMarker => File(p.join(rootPath, '.quran_db_version'));

  Directory get jsonDir => Directory(p.join(rootPath, 'quran'));
  File get jsonFile => File(p.join(jsonDir.path, jsonFileName));

  Directory get cacheDir => Directory(p.join(rootPath, 'cache'));

  Directory fontsDir(int version) => Directory(p.join(
        rootPath,
        'fonts',
        version == QuranConstants.versionKingFahd1441Colored
            ? '1441colored'
            : '1441normal',
      ));

  File fontsReadyMarker(int version) =>
      File(p.join(rootPath, '.quran_fonts_ready_$version'));

  /// Fonts are only downloaded for the two 1441 prints.
  static bool versionHasDownloadableFonts(int version) =>
      version == QuranConstants.versionKingFahd1441 ||
      version == QuranConstants.versionKingFahd1441Colored;

  /// True when the database is the current one ([dbVersion]) and has the
  /// Mushaf of [version].
  bool isDbReady([int version = QuranConstants.versionKingFahd1441]) =>
      isDbUsable(version) &&
      dbVersionMarker.existsSync() &&
      dbVersionMarker.readAsStringSync().trim() == '$dbVersion';

  /// True when the database is there and has the Mushaf of [version], even if
  /// it is an older one.
  bool isDbUsable([int version = QuranConstants.versionKingFahd1441]) {
    if (!dbFile.existsSync()) return false;
    final riwaya = Riwaya.of(version);
    return riwaya == null || QuranDatabase.hasTable(dbFile.path, 'glyphs_${riwaya.key}');
  }

  bool isJsonReady() => jsonFile.existsSync();

  /// Only Hafs reads `quran.json`: the other riwayat are all in the database.
  static bool needsJson(int version) => Riwaya.of(version) == null;

  bool isFontsReady(int version) {
    if (!versionHasDownloadableFonts(version)) return true;
    return fontsReadyMarker(version).existsSync();
  }

  /// DB + JSON of [version] are ready (enough for search / index screens).
  bool isDataReady([int version = QuranConstants.versionKingFahd1441]) =>
      isDbReady(version) && (!needsJson(version) || isJsonReady());

  /// DB + JSON + fonts for [version] are ready.
  bool isAllReady(int version) => isDataReady(version) && isFontsReady(version);

  /// The font file of [page] (`p<page>.ttf`). The zip may contain a single
  /// top-level folder, so one nested level is checked too.
  File? pageFontFile(int version, int page) {
    final dir = fontsDir(version);
    final name = 'p$page.ttf';
    final flat = File(p.join(dir.path, name));
    if (flat.existsSync()) return flat;
    if (!dir.existsSync()) return null;
    for (final entity in dir.listSync()) {
      if (entity is Directory) {
        final nested = File(p.join(entity.path, name));
        if (nested.existsSync()) return nested;
      }
    }
    return null;
  }
}
