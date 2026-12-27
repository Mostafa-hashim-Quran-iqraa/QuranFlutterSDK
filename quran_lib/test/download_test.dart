import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_lib/src/data/quran_download_manager.dart';
import 'package:quran_lib/src/data/quran_storage.dart';

/// Serves a file as S3 does, and cuts the connection after [cuts] bytes of each
/// answer, for as long as there are any.
class _Server {
  _Server(this.file, {this.cuts = const []});

  Uint8List file;
  String etag = '"a"';
  List<int> cuts;
  final ranges = <String?>[];

  http.Client get client => MockClient.streaming((request, _) async {
        final range = request.headers['Range'];
        ranges.add(range);
        var from = 0;
        if (range != null && request.headers['If-Range'] == etag) {
          from = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)![1]!);
        }
        final body = file.sublist(from);
        final cut = cuts.isEmpty ? null : cuts.first;
        if (cut != null) cuts = cuts.sublist(1);
        Stream<List<int>> send() async* {
          yield body.sublist(0, cut ?? body.length);
          if (cut != null) throw const SocketException('Software caused connection abort');
        }

        return http.StreamedResponse(send(), from > 0 ? 206 : 200,
            contentLength: body.length,
            headers: {
              'etag': etag,
              if (from > 0)
                'content-range': 'bytes $from-${file.length - 1}/${file.length}',
            });
      });
}

Uint8List _zip(String text) => Uint8List.fromList(
    ZipEncoder().encode(Archive()..addFile(ArchiveFile.string('quran.db', text))));

void main() {
  late Directory root;
  late QuranStorage storage;
  final text = List.generate(500, (i) => '$i').join(' ');

  setUp(() {
    root = Directory.systemTemp.createTempSync('quran_dl_test');
    storage = QuranStorage(root.path);
  });
  tearDown(() => root.deleteSync(recursive: true));

  QuranDownloadManager manager(_Server server, {int tries = 3}) =>
      QuranDownloadManager(storage,
          client: server.client,
          retryDelays: List.filled(tries - 1, Duration.zero));

  test('a cut download goes on by itself from where it stopped', () async {
    final server = _Server(_zip(text), cuts: [300, 200]);
    final progress = <int>[];
    await manager(server).setupDb(onProgress: progress.add);
    expect(server.ranges, [null, 'bytes=300-', 'bytes=500-']);
    expect(storage.dbFile.readAsStringSync(), text);
    expect(progress, [...progress]..sort(), reason: 'never goes back');
    expect(storage.cacheDir.listSync(), isEmpty);
  });

  test('tries as long as each one brings something', () async {
    final server = _Server(_zip(text), cuts: List.filled(9, 50));
    await manager(server, tries: 2).setupDb();
    expect(storage.dbFile.readAsStringSync(), text);
  });

  test('what came is kept for the next time after a failure', () async {
    final server = _Server(_zip(text), cuts: [400, 0, 0, 0]);
    await expectLater(manager(server).setupDb(), throwsA(isA<SocketException>()));
    expect(storage.dbFile.existsSync(), isFalse);

    server
      ..cuts = []
      ..ranges.clear();
    final progress = <int>[];
    await manager(server).setupDb(onProgress: progress.add);
    expect(server.ranges, ['bytes=400-']);
    expect(progress.first, greaterThan(0));
    expect(storage.dbFile.readAsStringSync(), text);
  });

  test('a file replaced on the server starts anew', () async {
    final server = _Server(_zip(text), cuts: [400, 0, 0, 0]);
    await expectLater(manager(server).setupDb(), throwsA(anything));
    final other = text.split(' ').reversed.join(' ');
    server
      ..file = _zip(other)
      ..etag = '"b"'
      ..cuts = [];
    await manager(server).setupDb();
    expect(storage.dbFile.readAsStringSync(), other);
  });

  test('a file that is not there is not asked for again', () async {
    var asked = 0;
    final client = MockClient((_) async {
      asked++;
      return http.Response('', 404);
    });
    final missing = QuranDownloadManager(storage,
        client: client, retryDelays: const [Duration.zero]);
    await expectLater(missing.setupDb(), throwsA(isA<HttpException>()));
    expect(asked, 1);
  });

  test('a spoiled zip is not kept', () async {
    final server = _Server(Uint8List(900));
    await expectLater(manager(server).setupDb(), throwsA(anything));
    expect(storage.dbFile.existsSync(), isFalse);
    server.file = _zip(text);
    server.ranges.clear();
    await manager(server).setupDb();
    expect(server.ranges, [null]);
  });
}
