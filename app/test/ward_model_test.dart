import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/src/data/app_models.dart';
import 'package:quran_app/src/data/app_stores.dart';
import 'package:quran_lib/quran_lib.dart';

void main() {
  const ward = WardModel(2, 10, 2, 20);

  test('the end moves, but not before the start', () {
    expect(ward.endingAt(3, 1), const WardModel(2, 10, 3, 1));
    expect(ward.endingAt(2, 10), const WardModel(2, 10, 2, 10));
    expect(ward.endingAt(2, 9), isNull);
    expect(ward.endingAt(1, 7), isNull);
  });

  test('a start after the end begins a new portion', () {
    expect(ward.startingAt(2, 5), const WardModel(2, 5, 2, 20));
    expect(ward.startingAt(3, 1), const WardModel(3, 1, 3, 1));
  });

  test('each riwaya keeps its own marks, and Hafs the ones it had', () {
    expect(riwayaKey('quran_ward', QuranConstants.versionKingFahd1441), 'quran_ward');
    expect(riwayaKey('quran_ward', QuranConstants.versionKingFahd1441Colored), 'quran_ward');
    expect(riwayaKey('quran_ward', QuranConstants.versionWarsh), 'quran_ward_warsh');
    expect(riwayaKey('quran_ward', QuranConstants.versionSusi), 'quran_ward_susi');
  });
}
