import '../quran_constants.dart';

/// The riwayat other than Hafs, as the King Fahd Complex prints them. Each has
/// its own tables in `quran.db`, whose names end in [key], and one font for all
/// its pages, [fontFamily], which comes with the library.
enum Riwaya {
  warsh(QuranConstants.versionWarsh, 'warsh', 'QuranRiwayaWarsh'),
  qalun(QuranConstants.versionQalun, 'qalun', 'QuranRiwayaQalun'),
  shubah(QuranConstants.versionShubah, 'shubah', 'QuranRiwayaShubah'),
  duri(QuranConstants.versionDuri, 'duri', 'QuranRiwayaDuri'),
  susi(QuranConstants.versionSusi, 'susi', 'QuranRiwayaSusi');

  const Riwaya(this.version, this.key, this.fontFamily);

  final int version;
  final String key;

  /// Declared in the library's pubspec: use it with `package: 'quran_lib'`.
  final String fontFamily;

  /// Null for the versions of Hafs.
  static Riwaya? of(int version) {
    for (final riwaya in values) {
      if (riwaya.version == version) return riwaya;
    }
    return null;
  }
}
