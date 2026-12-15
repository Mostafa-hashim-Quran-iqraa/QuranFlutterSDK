import 'package:sqlite3/sqlite3.dart';

import '../models/quran_models.dart';

/// Synchronous read-only access to the downloaded `quran.db`.
///
/// Every method opens and closes the database, so it is safe to call from a
/// background isolate.
abstract final class QuranDatabase {
  static List<PageEntity> readPages(String dbPath) => _read(
        dbPath,
        'SELECT * FROM pages_v4',
        PageEntity.fromRow,
      );

  static List<WordEntity> readWords(String dbPath) => _read(
        dbPath,
        'SELECT * FROM words',
        WordEntity.fromRow,
      );

  static List<T> _read<T>(
    String dbPath,
    String sql,
    T Function(Map<String, Object?> row) map,
  ) {
    final db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
    try {
      return [for (final row in db.select(sql)) map(row)];
    } finally {
      db.close();
    }
  }
}
