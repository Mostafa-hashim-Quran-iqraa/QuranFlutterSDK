import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../quran_constants.dart';
import 'quran_database.dart';
import 'quran_riwaya.dart';
import 'quran_storage.dart';

typedef DownloadProgress = void Function(int percent);

/// Downloads, unzips and cleans up the Quran assets that are fetched at
/// runtime (DB, JSON, fonts).
class QuranDownloadManager {
  QuranDownloadManager(
    this.storage, {
    http.Client? client,
    this.retryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 4),
    ],
  }) : _client = client ?? http.Client();

  final QuranStorage storage;
  final http.Client _client;

  /// Waited before each new try of a cut download. They start over once a try
  /// brings something.
  final List<Duration> retryDelays;

  static const _base =
      'https://quran-iqraa-bucket.s3.us-east-2.amazonaws.com/app/quran/assets';
  static const quranDbUrl = '$_base/quranDB.zip';
  static const quranJsonUrl = '$_base/quranJson.zip';
  static const fontsPrint1441Url = '$_base/fontsPrint1441Normal.zip';
  static const fontsPrint1441ColoredUrl = '$_base/fontsPrint1441Colored.zip';

  /// Steps already running anywhere in the app, so two screens asking for the
  /// same files share one download instead of writing the same files twice.
  static final Map<String, Future<void>> _running = {};

  /// Downloads the database of [QuranStorage.dbVersion]. When that fails, an
  /// older database that has [version] is kept, as with no network, and the
  /// new one is asked for again the next time.
  Future<void> setupDb({
    DownloadProgress? onProgress,
    void Function()? onExtracting,
    int version = QuranConstants.versionKingFahd1441,
  }) =>
      _dedupe(quranDbUrl, () async {
        // Extracted apart, so a cut download never spoils a database that works.
        final temp = Directory(p.join(storage.cacheDir.path, 'quran_db_new'));
        try {
          await _downloadAndUnzip(quranDbUrl, temp, onProgress, onExtracting);
          final downloaded = File(p.join(temp.path, QuranStorage.dbFileName));
          if (!await downloaded.exists()) {
            throw const FileSystemException('No quran.db in the download');
          }
          final riwaya = Riwaya.of(version);
          if (riwaya != null &&
              !await _hasTableInIsolate(downloaded.path, 'glyphs_${riwaya.key}')) {
            throw QuranVersionNotAvailableException(version);
          }
          await storage.databaseDir.create(recursive: true);
          await downloaded.rename(storage.dbFile.path);
          await storage.dbVersionMarker.writeAsString('${QuranStorage.dbVersion}', flush: true);
        } on Object catch (e) {
          final recoverable = e is IOException || e is TimeoutException;
          // An old database is better than none.
          if (!recoverable || !storage.isDbUsable(version)) rethrow;
        } finally {
          if (await temp.exists()) await temp.delete(recursive: true);
        }
      });

  Future<void> setupJson({DownloadProgress? onProgress, void Function()? onExtracting}) =>
      _dedupe(quranJsonUrl, () => _downloadAndUnzip(
            quranJsonUrl, storage.jsonDir, onProgress, onExtracting));

  Future<void> setupFonts(
    int version, {
    DownloadProgress? onProgress,
    void Function()? onExtracting,
  }) {
    final url = switch (version) {
      QuranConstants.versionKingFahd1441 => fontsPrint1441Url,
      QuranConstants.versionKingFahd1441Colored => fontsPrint1441ColoredUrl,
      _ => null,
    };
    if (url == null) return Future.value(); // nothing to download
    return _dedupe(url, () async {
      await _downloadAndUnzip(url, storage.fontsDir(version), onProgress, onExtracting);
      // Sentinel so isFontsReady returns true on future launches.
      await storage.fontsReadyMarker(version).create(recursive: true);
    });
  }

  Future<void> _dedupe(String key, Future<void> Function() run) {
    final existing = _running[key];
    if (existing != null) return existing;
    // Block body on purpose: `=> _running.remove(key)` would return this very
    // future to whenComplete, which would then wait on itself forever.
    final future = run().whenComplete(() {
      _running.remove(key);
    });
    _running[key] = future;
    return future;
  }

  // ── Core: download → unzip → delete zip ─────────────────────────────────

  Future<void> _downloadAndUnzip(
    String url,
    Directory destDir,
    DownloadProgress? onProgress,
    void Function()? onExtracting,
  ) async {
    await storage.cacheDir.create(recursive: true);
    // The same name each time, so that a cut download is found again.
    final zipFile = File(p.join(storage.cacheDir.path, p.basename(url)));
    final etagFile = File('${zipFile.path}.etag');
    await _downloadFile(url, zipFile, etagFile, onProgress);
    try {
      onExtracting?.call();
      await _extractZipInIsolate(zipFile.path, destDir.path);
    } finally {
      // Always delete the zip to free space.
      if (await etagFile.exists()) await etagFile.delete();
      if (await zipFile.exists()) await zipFile.delete();
    }
  }

  /// The phone may cut the connection when its screen goes off: the download
  /// then goes on from where it stopped, now or the next time it is asked for.
  Future<void> _downloadFile(
    String url,
    File dest,
    File etagFile,
    DownloadProgress? onProgress,
  ) async {
    var tries = 0;
    while (true) {
      final had = await _lengthOf(dest);
      try {
        return await _downloadRest(url, dest, etagFile, onProgress);
      } on _Refused {
        rethrow;
      } on Object {
        if (await _lengthOf(dest) > had) tries = 0;
        if (tries >= retryDelays.length) rethrow;
        await Future<void>.delayed(retryDelays[tries++]);
      }
    }
  }

  Future<int> _lengthOf(File file) async =>
      await file.exists() ? await file.length() : 0;

  /// Asks for what is missing of [dest]. The server sends the whole file
  /// instead when its file is no longer the one of [etagFile].
  Future<void> _downloadRest(
    String url,
    File dest,
    File etagFile,
    DownloadProgress? onProgress,
  ) async {
    final uri = Uri.parse(url);
    final etag = await etagFile.exists() ? await etagFile.readAsString() : '';
    final have = etag.isEmpty ? 0 : await _lengthOf(dest);
    final request = http.Request('GET', uri)
      // Bytes as they are on the server, so that a range counts them.
      ..headers['Accept-Encoding'] = 'identity';
    if (have > 0) {
      request.headers['Range'] = 'bytes=$have-';
      request.headers['If-Range'] = etag;
    }
    final response =
        await _client.send(request).timeout(const Duration(seconds: 30));
    final status = response.statusCode;
    if (status == 416) {
      // Nothing is missing, or what is here is not of this file.
      await _drop(response);
      final whole = response.headers['content-range'] == 'bytes */$have';
      if (whole) return;
      await etagFile.delete();
      throw HttpException('HTTP $status', uri: uri);
    }
    if (status != 200 && status != 206) {
      await _drop(response);
      if (status >= 500 || status == 408 || status == 429) {
        throw HttpException('HTTP $status', uri: uri);
      }
      throw _Refused('HTTP $status', uri: uri);
    }
    var downloaded = status == 206 ? have : 0;
    final length = response.contentLength;
    final total = length == null ? -1 : downloaded + length;
    if (downloaded == 0) {
      // Without the old name first: the new bytes must never be taken for it.
      if (await etagFile.exists()) await etagFile.delete();
      await dest.writeAsBytes(const []);
      // A weak one cannot vouch for the bytes.
      if (response.headers['etag'] case final tag? when !tag.startsWith('W/')) {
        await etagFile.writeAsString(tag, encoding: utf8, flush: true);
      }
    }
    final file = await dest.open(mode: FileMode.append);
    var lastPct = -1;
    try {
      await for (final chunk
          in response.stream.timeout(const Duration(seconds: 20))) {
        await file.writeFrom(chunk);
        downloaded += chunk.length;
        if (total > 0) {
          final pct = (downloaded * 100 ~/ total).clamp(0, 99);
          if (pct != lastPct) {
            lastPct = pct;
            onProgress?.call(pct);
          }
        }
      }
    } finally {
      await file.close();
    }
    if (total > 0 && downloaded != total) {
      throw HttpException('Incomplete download ($downloaded of $total bytes)',
          uri: uri);
    }
  }

  /// Lets go of the connection without reading its answer.
  Future<void> _drop(http.StreamedResponse response) =>
      response.stream.listen(null).cancel();
}

/// The downloaded database does not have the Mushaf of [version].
class QuranVersionNotAvailableException extends FileSystemException {
  const QuranVersionNotAvailableException(this.version)
      : super('This Mushaf is not in the downloaded database');

  final int version;
}

/// An answer that asking again does not change.
class _Refused extends HttpException {
  const _Refused(super.message, {super.uri});
}

// Top-level, so that the closures only capture their plain arguments.
Future<bool> _hasTableInIsolate(String dbPath, String table) =>
    Isolate.run(() => QuranDatabase.hasTable(dbPath, table));

Future<void> _extractZipInIsolate(String zipPath, String destDir) =>
    Isolate.run(() => extractZipSafely(zipPath, destDir));

/// Extracts [zipPath] into [destDir].
///
/// Files are first extracted into a staging folder and only moved into
/// [destDir] once the whole archive was extracted, so a crash in the middle
/// never leaves a half-written `quran.db` that would later look "ready".
/// Entries that would escape [destDir] (zip-slip) are rejected.
void extractZipSafely(String zipPath, String destDir) {
  final dest = Directory(destDir)..createSync(recursive: true);
  final staging = Directory(
      '${dest.path}.staging_${DateTime.now().microsecondsSinceEpoch}')
    ..createSync(recursive: true);
  final input = InputFileStream(zipPath);
  try {
    final archive = ZipDecoder().decodeStream(input);
    if (archive.isEmpty) throw FileSystemException('Not a zip', zipPath);
    final stagingRoot = p.normalize(p.absolute(staging.path));
    for (final entry in archive) {
      final outPath = p.normalize(p.join(stagingRoot, entry.name));
      if (!p.isWithin(stagingRoot, outPath)) {
        throw FileSystemException('Unsafe path in zip', entry.name);
      }
      if (entry.isFile) {
        File(outPath).parent.createSync(recursive: true);
        final output = OutputFileStream(outPath);
        try {
          entry.writeContent(output);
        } finally {
          output.closeSync();
        }
      } else {
        Directory(outPath).createSync(recursive: true);
      }
    }
    archive.clearSync();
    input.closeSync();

    // Move the extracted top-level entries into place.
    for (final entity in staging.listSync()) {
      final target = p.join(dest.path, p.basename(entity.path));
      final type = FileSystemEntity.typeSync(target);
      if (type == FileSystemEntityType.directory) {
        Directory(target).deleteSync(recursive: true);
      } else if (type != FileSystemEntityType.notFound) {
        File(target).deleteSync();
      }
      entity.renameSync(target);
    }
  } finally {
    input.closeSync();
    if (staging.existsSync()) staging.deleteSync(recursive: true);
  }
}
