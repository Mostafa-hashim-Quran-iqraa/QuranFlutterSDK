import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_lib/quran_lib.dart';
import 'package:sqlite3/sqlite3.dart';

/// A `quran.db` with the tables of [riwayat] only.
Uint8List _dbZip(Directory dir, List<String> riwayat, {String name = 'db'}) {
  final file = File('${dir.path}/$name.db');
  final db = sqlite3.open(file.path);
  db.execute('CREATE TABLE pages_v4 (id INTEGER)');
  for (final key in riwayat) {
    db.execute('CREATE TABLE glyphs_$key (id INTEGER)');
  }
  db.close();
  return Uint8List.fromList(ZipEncoder().encode(
      Archive()..addFile(ArchiveFile.bytes('quran.db', file.readAsBytesSync()))));
}

void main() {
  late Directory root;
  late Directory work;
  late QuranStorage storage;

  setUp(() {
    root = Directory.systemTemp.createTempSync('quran_db_version');
    work = Directory.systemTemp.createTempSync('quran_db_files');
    storage = QuranStorage(root.path);
  });
  tearDown(() {
    root.deleteSync(recursive: true);
    work.deleteSync(recursive: true);
  });

  QuranDownloadManager manager(Future<http.Response> Function() answer) =>
      QuranDownloadManager(storage,
          client: MockClient((request) {
            expect(request.headers['Accept-Encoding'], 'identity');
            return answer();
          }),
          retryDelays: const []);

  test('a database without the version is downloaded again, then marked', () async {
    storage.databaseDir.createSync(recursive: true);
    storage.dbFile.writeAsBytesSync(const [1]);
    expect(storage.isDbUsable(), isTrue);
    expect(storage.isDbReady(), isFalse);

    final zip = _dbZip(work, ['warsh']);
    await manager(() async => http.Response.bytes(zip, 200)).setupDb();
    expect(storage.isDbReady(), isTrue);
    expect(storage.isDbReady(QuranConstants.versionWarsh), isTrue);
    expect(storage.isDbReady(QuranConstants.versionQalun), isFalse);
    expect(storage.dbVersionMarker.readAsStringSync(), '${QuranStorage.dbVersion}');
    expect(storage.cacheDir.listSync(), isEmpty);
  });

  test('an old database is kept when the new one cannot be downloaded', () async {
    storage.databaseDir.createSync(recursive: true);
    File('${work.path}/old.zip').writeAsBytesSync(_dbZip(work, [], name: 'old'));
    File('${work.path}/old.db').copySync(storage.dbFile.path);
    final before = storage.dbFile.readAsBytesSync();

    // Hafs is in the old one: it is used for now.
    await manager(() async => throw const SocketException('offline')).setupDb();
    expect(storage.dbFile.readAsBytesSync(), before);
    expect(storage.isDbReady(), isFalse, reason: 'asked for again next time');

    // Warsh is not: the reader is told.
    await expectLater(
      manager(() async => throw const SocketException('offline'))
          .setupDb(version: QuranConstants.versionWarsh),
      throwsA(isA<SocketException>()),
    );
  });

  test('a riwaya the server does not have yet is said so, and nothing is replaced', () async {
    storage.databaseDir.createSync(recursive: true);
    storage.dbFile.writeAsBytesSync(const [7]);
    final zip = _dbZip(work, ['warsh']);
    await expectLater(
      manager(() async => http.Response.bytes(zip, 200))
          .setupDb(version: QuranConstants.versionSusi),
      throwsA(isA<QuranVersionNotAvailableException>()),
    );
    expect(storage.dbFile.readAsBytesSync(), const [7]);
    expect(storage.dbVersionMarker.existsSync(), isFalse);
  });

  test('only Hafs needs quran.json', () {
    expect(QuranStorage.needsJson(QuranConstants.versionKingFahd1441), isTrue);
    expect(QuranStorage.needsJson(QuranConstants.versionKingFahd1441Colored), isTrue);
    for (final v in [3, 4, 5, 6, 7]) {
      expect(QuranStorage.needsJson(v), isFalse);
      expect(QuranStorage.versionHasDownloadableFonts(v), isFalse);
    }
  });
}
