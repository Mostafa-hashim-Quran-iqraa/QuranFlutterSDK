import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../quran_constants.dart';
import 'quran_storage.dart';

typedef DownloadProgress = void Function(int percent);

/// Downloads, unzips and cleans up the Quran assets that are fetched at
/// runtime (DB, JSON, fonts).
class QuranDownloadManager {
  QuranDownloadManager(this.storage, {http.Client? client})
      : _client = client ?? http.Client();

  final QuranStorage storage;
  final http.Client _client;

  static const _base =
      'https://quran-iqraa-bucket.s3.us-east-2.amazonaws.com/app/quran/assets';
  static const quranDbUrl = '$_base/quranDB.zip';
  static const quranJsonUrl = '$_base/quranJson.zip';
  static const fontsPrint1441Url = '$_base/fontsPrint1441Normal.zip';
  static const fontsPrint1441ColoredUrl = '$_base/fontsPrint1441Colored.zip';

  /// Steps already running anywhere in the app, so two screens asking for the
  /// same files share one download instead of writing the same files twice.
  static final Map<String, Future<void>> _running = {};

  Future<void> setupDb({DownloadProgress? onProgress, void Function()? onExtracting}) =>
      _dedupe(quranDbUrl, () => _downloadAndUnzip(
            quranDbUrl, storage.databaseDir, onProgress, onExtracting));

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
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final zipFile = File(p.join(storage.cacheDir.path, 'quran_dl_$stamp.zip'));
    try {
      await _downloadFile(url, zipFile, onProgress);
      onExtracting?.call();
      await _extractZipInIsolate(zipFile.path, destDir.path);
    } finally {
      // Always delete the zip to free space.
      if (await zipFile.exists()) await zipFile.delete();
    }
  }

  Future<void> _downloadFile(String url, File dest, DownloadProgress? onProgress) async {
    final response = await _client
        .send(http.Request('GET', Uri.parse(url)))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: Uri.parse(url));
    }
    final total = response.contentLength ?? -1;
    final sink = dest.openWrite();
    var downloaded = 0;
    var lastPct = -1;
    try {
      await for (final chunk
          in response.stream.timeout(const Duration(seconds: 60))) {
        sink.add(chunk);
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
      await sink.close();
    }
    if (total > 0 && downloaded != total) {
      throw HttpException('Incomplete download ($downloaded of $total bytes)',
          uri: Uri.parse(url));
    }
  }
}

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
